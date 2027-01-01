// 動いているサーバーに対して、ひと通り確かめる: node test.mjs http://127.0.0.1:8787
import assert from 'node:assert/strict'
import { createHash, randomUUID } from 'node:crypto'

const server = process.argv[2] ?? 'http://127.0.0.1:8787'
async function call(method, path, { token, body, raw } = {}) {
  const r = await fetch(server + path, { method, headers: token ? { Authorization: `Bearer ${token}` } : {}, body: raw ?? (body && JSON.stringify(body)) })
  const text = await r.text()
  let data = text
  try { data = JSON.parse(text) } catch {}
  return { status: r.status, data }
}
const person = name => ({ id: randomUUID(), name, icon: 'smile', tint: 'brand' })
const [a, b, c] = [person('A'), person('B'), person('C')]
const sync = async (token, me, since, changes) => {
  const r = await call('POST', '/sync', { token, body: { since, changes, me } })
  assert.equal(r.status, 200, JSON.stringify(r.data))
  return r.data
}

const made = (await call('POST', '/groups', { body: { me: a } })).data
assert.match(made.code, /^[2-9A-HJ-NP-Z]{10}$/)
const A = made.token
assert.equal((await call('POST', '/join', { body: { code: '2222222222', me: b } })).status, 404)
assert.equal((await call('POST', '/join', { body: { code: "' OR 1=1", me: b } })).status, 404)
assert.equal((await call('POST', '/join', { body: { code: made.code } })).status, 400)
const B = (await call('POST', '/join', { body: { code: made.code, me: b } })).data.token

// 送る、受け取る
const id = randomUUID(), other = randomUUID()
let r = await sync(A, a, 0, [{ id, type: 'item', base: 0, data: '{"title":"海"}' }, { id: other, type: 'genre', base: 0, data: '{}' }])
assert.deepEqual([r.rev, r.accepted.length, r.records.length, r.members.length], [1, 2, 0, 2])
r = await sync(B, b, 0, [])
assert.deepEqual([r.rev, r.records.length, r.records.find(x => x.id === id).data], [1, 2, '{"title":"海"}'])
// 古い版からの変更は受け取らず、今の内容を返す
r = await sync(B, b, 1, [{ id, type: 'item', base: 1, data: '{"title":"山"}' }])
assert.deepEqual([r.rev, r.accepted], [2, [id]])
r = await sync(A, a, 1, [{ id, type: 'item', base: 1, data: '{"title":"川"}' }, { id: other, type: 'genre', base: 1, data: null }])
assert.deepEqual([r.accepted, r.records.map(x => x.data)], [[other], ['{"title":"山"}']])
// 削除も伝わり、消したものを戻せる
r = await sync(B, b, 2, [])
assert.deepEqual(r.records.map(x => [x.id, x.data]), [[other, null]])
r = await sync(B, b, r.rev, [{ id: other, type: 'genre', base: r.records[0].rev, data: '{"name":"x"}' }])
assert.deepEqual(r.accepted, [other])
// 名前の変更
r = await sync(A, { ...a, name: 'AA' }, r.rev, [])
assert.deepEqual(r.members.map(m => m.name), ['AA', 'B'])
assert.ok(r.members.every(m => !('token' in m)))

// 写真
const photo = Buffer.alloc(1_300_000, 7).toString('base64'), hash = createHash('sha256').update('x').digest('hex')
assert.equal((await call('POST', `/photos/${hash}`, { token: A })).data.exists, false)
assert.equal((await call('PUT', `/photos/${hash}`, { token: A, raw: photo })).status, 200)
assert.equal((await call('POST', `/photos/${hash}`, { token: B })).data.exists, true)
assert.equal((await call('GET', `/photos/${hash}`, { token: B })).data, photo)
assert.equal((await call('PUT', `/photos/${hash}`, { token: A, raw: 'x'.repeat(1_900_001) })).status, 413)

// 別のグループからは見えない
const C = (await call('POST', '/groups', { body: { me: c } })).data.token
assert.equal((await sync(C, c, 0, [])).records.length, 0)
assert.equal((await call('GET', `/photos/${hash}`, { token: C })).status, 404)
await call('DELETE', `/members/${a.id}`, { token: C })
assert.equal((await sync(A, a, 0, [])).members.length, 2)
assert.equal((await call('POST', '/sync', { body: {} })).status, 404)
assert.equal((await call('POST', '/sync', { token: '0'.repeat(64), body: {} })).status, 401)
assert.equal((await call('POST', '/sync', { token: A, body: { since: 0, me: a, changes: [{ id: 'x', type: 'other', base: 0, data: '' }] } })).status, 400)

// 招待のページとコードの作り直し
assert.ok((await call('GET', `/i/${made.code}`)).data.includes(`withist://join/${made.code}`))
assert.equal((await call('GET', '/i/%3Cscript%3E')).status, 404)
const code = (await call('POST', '/code', { token: A })).data.code
assert.equal((await call('POST', '/join', { body: { code: made.code, me: c } })).status, 404)
// 外すと入れなくなり、コードも変わる
assert.equal((await call('DELETE', `/members/${b.id}`, { token: A })).status, 200)
assert.equal((await call('POST', '/sync', { token: B, body: {} })).status, 401)
assert.notEqual((await sync(A, a, 0, [])).code, code)
// 最後の1人が抜けると、全部消える
await call('DELETE', `/members/${a.id}`, { token: A })
await call('DELETE', `/members/${c.id}`, { token: C })
assert.equal((await call('POST', '/sync', { token: A, body: {} })).status, 401)
console.log('すべて通りました')
