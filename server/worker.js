// Withist の共有サーバー。グループごとに、項目・カテゴリ・写真の変更をやり取りする
const LIMIT = { members: 20, records: 5000, photos: 800, groups: 500, recordSize: 32_000, body: 1_000_000, photoSize: 1_900_000, database: 450_000_000 }
const ALPHABET = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'
const CODE = /^[2-9A-HJ-NP-Z]{10}$/
const HASH = /^[0-9a-f]{64}$/

class Refusal extends Error {
  constructor(status, error) { super(error); this.status = status }
}

const json = (body, status = 200) => Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } })
const newCode = () => Array.from(crypto.getRandomValues(new Uint8Array(10)), b => ALPHABET[b % 32]).join('')
const hex = bytes => Array.from(new Uint8Array(bytes), b => b.toString(16).padStart(2, '0')).join('')
const digest = async text => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)))
const isText = (value, max) => typeof value === 'string' && value.length <= max

async function body(request) {
  const text = await request.text()
  if (text.length > LIMIT.body) throw new Refusal(413, 'too_large')
  try { return JSON.parse(text) ?? {} } catch { throw new Refusal(400, 'bad_request') }
}

function profile(me) {
  if (!me || !isText(me.id, 64) || !me.id || !isText(me.name, 60) || !isText(me.icon, 60) || !isText(me.tint, 30)) throw new Refusal(400, 'bad_request')
  return me
}

async function limited(limiter, key) {
  if (!(await limiter.limit({ key })).success) throw new Refusal(429, 'too_many_requests')
}

const addMember = (env, group, me, token) =>
  // 同じ人が入り直したときは、新しい鍵に差し替える
  env.DB.prepare(`INSERT INTO members (group_id, id, token, name, icon, tint, joined) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
    ON CONFLICT (group_id, id) DO UPDATE SET token = excluded.token, name = excluded.name, icon = excluded.icon, tint = excluded.tint`)
    .bind(group, me.id, token, me.name, me.icon, me.tint, Date.now())

async function create(request, env) {
  const me = profile((await body(request)).me)
  const { count } = await env.DB.prepare('SELECT count(*) AS count FROM groups').first()
  if (count >= LIMIT.groups) throw new Refusal(507, 'full')
  const id = crypto.randomUUID(), code = newCode(), token = hex(crypto.getRandomValues(new Uint8Array(32)))
  await env.DB.batch([
    env.DB.prepare('INSERT INTO groups (id, code, created) VALUES (?1, ?2, ?3)').bind(id, code, Date.now()),
    addMember(env, id, me, await digest(token)),
  ])
  return json({ token, code })
}

async function join(request, env) {
  const { code, me } = await body(request)
  profile(me)
  if (!isText(code, 10) || !CODE.test(code)) throw new Refusal(404, 'no_group')
  const group = await env.DB.prepare(`SELECT id, (SELECT count(*) FROM members WHERE group_id = groups.id AND id != ?2) AS others FROM groups WHERE code = ?1`)
    .bind(code, me.id).first()
  if (!group) throw new Refusal(404, 'no_group')
  if (group.others >= LIMIT.members) throw new Refusal(409, 'group_full')
  const token = hex(crypto.getRandomValues(new Uint8Array(32)))
  await addMember(env, group.id, me, await digest(token)).run()
  return json({ token, code })
}

/** 手元の変更を受け取り、前回から変わったものを返す */
async function sync(request, env, { group, id }) {
  const { since, changes = [], me } = await body(request)
  profile({ ...me, id })
  if (!Number.isInteger(since) || since < 0 || !Array.isArray(changes) || changes.length > 100) throw new Refusal(400, 'bad_request')
  for (const c of changes) {
    if (!c || !isText(c.id, 64) || !c.id || !['item', 'genre'].includes(c.type) || !Number.isInteger(c.base)
      || !(c.data === null || isText(c.data, LIMIT.recordSize))) throw new Refusal(400, 'bad_request')
  }

  const db = env.DB, write = []
  if (changes.length) {
    write.push(
      db.prepare('UPDATE groups SET rev = rev + 1 WHERE id = ?1').bind(group),
      // 送り手が見ていた版(base)から変わっていたら受け取らない。送り手が合わせ直して、もう一度送る
      db.prepare(`INSERT INTO records (group_id, id, type, rev, data)
        SELECT ?1, c.value ->> 'id', c.value ->> 'type', (SELECT rev FROM groups WHERE id = ?1), c.value ->> 'data' FROM json_each(?2) c
        WHERE coalesce((SELECT rev FROM records WHERE group_id = ?1 AND id = c.value ->> 'id'), 0) = c.value ->> 'base'
          AND (c.value ->> 'base' > 0 OR (SELECT count(*) FROM records WHERE group_id = ?1) < ?3)
        ON CONFLICT (group_id, id) DO UPDATE SET rev = excluded.rev, data = excluded.data
        RETURNING id`).bind(group, JSON.stringify(changes), LIMIT.records))
  }
  const results = await db.batch([
    ...write,
    db.prepare('UPDATE members SET name = ?3, icon = ?4, tint = ?5 WHERE group_id = ?1 AND id = ?2 AND (name, icon, tint) IS NOT (?3, ?4, ?5)')
      .bind(group, id, me.name, me.icon, me.tint),
    db.prepare('SELECT rev, code FROM groups WHERE id = ?1').bind(group),
    db.prepare('SELECT id, type, rev, data FROM records WHERE group_id = ?1 AND rev > ?2 ORDER BY rev').bind(group, since),
    db.prepare('SELECT id, name, icon, tint FROM members WHERE group_id = ?1 ORDER BY joined').bind(group),
  ])
  const [info, records, members] = results.slice(-3).map(r => r.results)
  const accepted = new Set(write.length ? results[1].results.map(r => r.id) : [])
  return json({
    rev: info[0].rev, code: info[0].code, members, accepted: [...accepted],
    records: records.filter(r => !(accepted.has(r.id) && r.rev === info[0].rev)),
  })
}

async function photo(request, env, { group }, hash) {
  if (!HASH.test(hash)) throw new Refusal(404, 'not_found')
  const db = env.DB
  switch (request.method) {
    case 'GET': {
      const row = await db.prepare('SELECT data FROM photos WHERE group_id = ?1 AND hash = ?2').bind(group, hash).first()
      if (!row) throw new Refusal(404, 'not_found')
      return new Response(row.data, { headers: { 'Content-Type': 'text/plain', 'Cache-Control': 'no-store' } })
    }
    case 'POST': {
      // もうあるかを確かめる。これから使うので、片付けの対象からしばらく外す
      const { meta } = await db.prepare('UPDATE photos SET used = ?3 WHERE group_id = ?1 AND hash = ?2').bind(group, hash, Date.now()).run()
      return json({ exists: meta.changes > 0 })
    }
    case 'PUT': {
      const data = await request.text()
      if (!data || data.length > LIMIT.photoSize) throw new Refusal(413, 'too_large')
      const { results, meta } = await db.prepare('SELECT count(*) AS count FROM photos WHERE group_id = ?1').bind(group).all()
      if (results[0].count >= LIMIT.photos || meta.size_after > LIMIT.database) throw new Refusal(507, 'full')
      await db.prepare('INSERT INTO photos (group_id, hash, used, data) VALUES (?1, ?2, ?3, ?4) ON CONFLICT (group_id, hash) DO UPDATE SET used = excluded.used')
        .bind(group, hash, Date.now(), data).run()
      return json({})
    }
  }
  throw new Refusal(405, 'method')
}

/** 抜ける、または外す。外したときは、同じ招待で戻れないようにコードも変える。最後の1人が抜けたら全部消す */
async function removeMember(env, me, target) {
  const db = env.DB, group = me.group
  await db.batch([
    db.prepare('DELETE FROM members WHERE group_id = ?1 AND id = ?2').bind(group, target),
    ...(target === me.id ? [] : [db.prepare('UPDATE groups SET code = ?2 WHERE id = ?1').bind(group, newCode())]),
    db.prepare('DELETE FROM groups WHERE id = ?1 AND NOT EXISTS (SELECT 1 FROM members WHERE group_id = ?1)').bind(group),
    db.prepare('DELETE FROM records WHERE group_id = ?1 AND NOT EXISTS (SELECT 1 FROM groups WHERE id = ?1)').bind(group),
    db.prepare('DELETE FROM photos WHERE group_id = ?1 AND NOT EXISTS (SELECT 1 FROM groups WHERE id = ?1)').bind(group),
  ])
  return json({})
}

function invitePage(code) {
  const shown = `${code.slice(0, 5)}-${code.slice(5)}`
  return new Response(`<!doctype html><html lang="ja"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<meta name="robots" content="noindex"><title>Withistへの招待</title>
<style>:root{color-scheme:light dark}body{font:17px/1.6 system-ui,sans-serif;display:grid;place-content:center;justify-items:center;gap:20px;min-height:90vh;margin:0;padding:24px;box-sizing:border-box;text-align:center}
h1{font-size:24px;margin:0}a{background:#006c99;color:#fff;text-decoration:none;font-weight:600;padding:12px 32px;border-radius:99px}
code{font:600 24px/1 ui-monospace,monospace;letter-spacing:.06em;user-select:all}</style>
<h1>Withistへの招待</h1><a href="withist://join/${code}">Withistで開く</a><code>${shown}</code></html>`, {
    headers: {
      'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'",
    },
  })
}

async function route(request, env) {
  const { pathname } = new URL(request.url), { method } = request
  const [, first, second, ...rest] = pathname.split('/')
  if (rest.length) throw new Refusal(404, 'not_found')
  if (method === 'GET' && first === 'i' && CODE.test(second)) return invitePage(second)

  const ip = request.headers.get('CF-Connecting-IP') ?? 'local'
  if (method === 'POST' && !second && (first === 'groups' || first === 'join')) {
    await limited(env.ENTER, ip)
    return first === 'groups' ? create(request, env) : join(request, env)
  }

  const token = request.headers.get('Authorization')?.match(/^Bearer ([0-9a-f]{64})$/)?.[1]
  if (!token) throw new Refusal(404, 'not_found')
  await limited(env.USE, token)
  const me = await env.DB.prepare('SELECT group_id AS "group", id FROM members WHERE token = ?1').bind(await digest(token)).first()
  if (!me) throw new Refusal(401, 'not_member')

  if (method === 'POST' && first === 'sync' && !second) return sync(request, env, me)
  if (first === 'photos' && second) return photo(request, env, me, second)
  if (method === 'DELETE' && first === 'members' && second) return removeMember(env, me, decodeURIComponent(second))
  if (method === 'POST' && first === 'code' && !second) {
    const code = newCode()
    await env.DB.prepare('UPDATE groups SET code = ?2 WHERE id = ?1').bind(me.group, code).run()
    return json({ code })
  }
  throw new Refusal(404, 'not_found')
}

export default {
  async fetch(request, env) {
    try {
      return await route(request, env)
    } catch (error) {
      if (error instanceof Refusal) return json({ error: error.message }, error.status)
      console.error(error)
      return json({ error: 'server' }, 500)
    }
  },

  /** 1日1回、どの項目からも使われなくなった写真を消す */
  async scheduled(_, env) {
    await env.DB.prepare(`DELETE FROM photos WHERE used < ?1
      AND NOT EXISTS (SELECT 1 FROM records r WHERE r.group_id = photos.group_id AND instr(r.data, photos.hash))`)
      .bind(Date.now() - 86_400_000).run()
  },
}
