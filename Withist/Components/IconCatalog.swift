// tools/export-qicons.mjs が書き出す。手で直さない
enum IconCatalog {
    struct Group {
        let title: String
        let icons: [String]
    }

    static let category: [Group] = [
        Group(title: "ごはん", icons: [
            "utensils", "chef-hat", "onigiri", "rice-bowl", "bento", "ramen", "soba", "sushi", "takoyaki", "okonomiyaki", "hot-pot",
            "yakitori", "gyoza", "ebi-fry", "curry", "omurice", "spaghetti", "pizza", "burger", "sandwich", "croissant", "steak",
            "cheese", "salad", "soup",
        ]),
        Group(title: "カフェ・お酒", icons: [
            "coffee", "iced-coffee", "green-tea", "bubble-tea", "juice", "beer", "wine", "champagne", "sake", "whiskey", "cocktail",
            "cake", "pancakes", "pudding", "parfait", "crepe", "ice-cream", "shaved-ice", "donut", "cookie", "macaron", "chocolate",
            "candy", "dango", "taiyaki", "strawberry", "peach",
        ]),
        Group(title: "おでかけ", icons: [
            "suitcase", "plane", "train", "shinkansen", "car", "camper", "bus", "bike", "motorcycle", "ship", "sailboat",
            "cable-car", "helicopter", "rocket", "hot-air-balloon", "passport", "map", "map-pin", "compass", "signpost",
            "footprints", "tent", "campfire", "picnic-basket", "hiking-boot", "onsen", "torii", "castle", "church", "mt-fuji",
            "tower", "pagoda", "bridge", "lighthouse", "island", "hotel", "cafe", "restaurant", "store", "park", "stadium", "camera",
            "binoculars",
        ]),
        Group(title: "自然・季節", icons: [
            "mountain", "wave", "waterfall", "sunset", "beach-umbrella", "sun", "moon-stars", "cloud", "rainbow", "snowflake",
            "flame", "leaf", "maple-leaf", "flower", "cherry-blossom", "sunflower", "rose", "bouquet", "tulip", "hydrangea",
            "clover", "tree", "palm-tree", "cactus", "potted-plant", "fireworks", "sparkler", "lantern", "uchiwa", "tsukimi",
            "pumpkin", "christmas-tree", "snowman", "kadomatsu", "shooting-star", "planet", "galaxy", "telescope",
        ]),
        Group(title: "いきもの", icons: [
            "cat", "dog", "rabbit", "hamster", "bear", "panda", "koala", "fox", "penguin", "owl", "bird", "chick", "dolphin",
            "whale", "tropical-fish", "jellyfish", "turtle", "butterfly", "otter", "capybara", "elephant", "giraffe", "lion",
            "horse", "unicorn", "dinosaur", "paw",
        ]),
        Group(title: "遊び・趣味", icons: [
            "ferris-wheel", "roller-coaster", "circus-tent", "party-hat", "balloon", "dice", "puzzle", "joystick", "gamepad",
            "playing-card", "darts", "billiards", "bowling", "karaoke", "theater", "clapperboard", "popcorn", "ticket", "music",
            "headphones", "guitar", "piano", "record-player", "palette", "brush", "book-open", "manga", "origami-crane", "yarn",
            "teddy-bear", "gacha", "magic-wand", "crystal-ball",
        ]),
        Group(title: "スポーツ", icons: [
            "soccer", "baseball", "basketball", "tennis", "volleyball", "golf", "shuttlecock", "swimming", "running", "hiking",
            "yoga-mat", "dumbbell", "ski", "snowboard", "surfboard", "ice-skate", "skateboard", "fishing-rod", "boxing-glove",
            "trophy", "medal", "flag",
        ]),
        Group(title: "買いもの・おしゃれ", icons: [
            "shopping-bag", "cart", "gift", "wallet", "yen", "piggy-bank", "t-shirt", "dress", "kimono", "hoodie", "coat", "sneaker",
            "high-heel", "cap", "straw-hat", "handbag", "sunglasses", "glasses", "watch", "ring", "necklace", "earrings", "lipstick",
            "perfume", "gem", "crown",
        ]),
        Group(title: "暮らし", icons: [
            "home", "building", "bed", "sofa", "lamp", "bulb", "bath", "shower", "fridge", "washing-machine", "frying-pan", "kettle",
            "mug", "candle", "vase", "photo-frame", "bookshelf", "tv", "laptop", "smartphone", "tools", "paint-roller", "scissors",
            "watering-can", "baby-bottle", "pill", "tooth", "key",
        ]),
        Group(title: "人・気持ち", icons: [
            "heart", "hand-heart", "heart-hands", "handshake", "users", "family", "couple", "baby", "wedding-rings", "love-letter",
            "message-heart", "quote", "calendar-heart", "smile", "laugh", "pray", "peace", "thumbs-up", "raising-hand",
        ]),
        Group(title: "学び・記録", icons: [
            "graduation-cap", "book", "notebook", "pencil", "sticky-note", "list-check", "calendar", "clock", "hourglass", "target",
            "briefcase", "globe", "translate", "flask", "microscope", "chart-growth", "bookmark", "star", "sparkles", "shapes",
        ]),
    ]

    static let avatar = [
            "smile", "laugh", "wink", "cool", "nerd", "star-eyes", "angel-face", "cat", "dog", "rabbit", "hamster", "bear", "panda",
            "koala", "fox", "wolf", "raccoon", "red-panda", "squirrel", "lion", "tiger", "monkey", "pig", "sheep", "alpaca",
            "elephant", "giraffe", "hedgehog", "capybara", "otter", "seal", "penguin", "owl", "chick", "duck", "flamingo", "frog",
            "turtle", "whale", "dolphin", "octopus", "unicorn", "dinosaur", "ghost", "robot", "alien", "astronaut", "onigiri",
            "strawberry", "sunflower", "cherry-blossom", "crown", "star", "heart", "user",
    ]

    /// 読み上げ用の名前
    static let names: [String: String] = [
            "alien": "宇宙人", "alpaca": "アルパカ", "angel-face": "天使の顔", "astronaut": "宇宙飛行士", "baby": "赤ちゃん", "baby-bottle": "哺乳びん",
            "balloon": "風船", "baseball": "野球", "basketball": "バスケットボール", "bath": "お風呂", "beach-umbrella": "ビーチパラソル", "bear": "くま",
            "bed": "ベッド", "beer": "ビール", "bento": "お弁当", "bike": "自転車", "billiards": "ビリヤード", "binoculars": "双眼鏡", "bird": "小鳥",
            "book": "本", "book-open": "開いた本", "bookmark": "ブックマーク", "bookshelf": "本棚", "bouquet": "花束", "bowling": "ボウリング",
            "boxing-glove": "ボクシング", "bridge": "橋", "briefcase": "ビジネスバッグ", "brush": "筆", "bubble-tea": "タピオカ", "building": "ビル",
            "bulb": "電球", "burger": "ハンバーガー", "bus": "バス", "butterfly": "ちょう", "cable-car": "ロープウェイ", "cactus": "サボテン",
            "cafe": "カフェ", "cake": "ケーキ", "calendar": "カレンダー", "calendar-heart": "記念日", "camera": "カメラ", "camper": "キャンピングカー",
            "campfire": "たき火", "candle": "ろうそく", "candy": "キャンディ", "cap": "ぼうし", "capybara": "カピバラ", "car": "車", "cart": "カート",
            "castle": "お城", "cat": "ねこ", "champagne": "シャンパン", "chart-growth": "成長グラフ", "cheese": "チーズ", "chef-hat": "コック帽",
            "cherry-blossom": "さくら", "chick": "ひよこ", "chocolate": "チョコレート", "christmas-tree": "クリスマスツリー", "church": "教会",
            "circus-tent": "サーカス", "clapperboard": "映画", "clock": "時計", "cloud": "雲", "clover": "クローバー", "coat": "コート",
            "cocktail": "カクテル", "coffee": "コーヒー", "compass": "コンパス", "cookie": "クッキー", "cool": "サングラスの顔", "couple": "カップル",
            "crepe": "クレープ", "croissant": "クロワッサン", "crown": "王冠", "crystal-ball": "水晶玉", "curry": "カレー", "dango": "だんご",
            "darts": "ダーツ", "dice": "サイコロ", "dinosaur": "恐竜", "dog": "いぬ", "dolphin": "いるか", "donut": "ドーナツ", "dress": "ワンピース",
            "duck": "あひる", "dumbbell": "ダンベル", "earrings": "イヤリング", "ebi-fry": "えびフライ", "elephant": "ぞう", "family": "家族",
            "ferris-wheel": "観覧車", "fireworks": "花火", "fishing-rod": "つり竿", "flag": "フラッグ", "flame": "炎", "flamingo": "フラミンゴ",
            "flask": "フラスコ", "flower": "花", "footprints": "足あと", "fox": "きつね", "fridge": "冷蔵庫", "frog": "かえる", "frying-pan": "フライパン",
            "gacha": "ガチャガチャ", "galaxy": "銀河", "gamepad": "ゲーム", "gem": "宝石", "ghost": "おばけ", "gift": "プレゼント", "giraffe": "きりん",
            "glasses": "めがね", "globe": "地球", "golf": "ゴルフ", "graduation-cap": "卒業", "green-tea": "お茶", "guitar": "ギター",
            "gyoza": "ぎょうざ", "hamster": "ハムスター", "hand-heart": "思いやり", "handbag": "ハンドバッグ", "handshake": "握手", "headphones": "ヘッドホン",
            "heart": "ハート", "heart-hands": "手でハート", "hedgehog": "はりねずみ", "helicopter": "ヘリコプター", "high-heel": "ハイヒール",
            "hiking": "ハイキング", "hiking-boot": "登山靴", "home": "ホーム", "hoodie": "パーカー", "horse": "うま", "hot-air-balloon": "気球",
            "hot-pot": "お鍋", "hotel": "ホテル", "hourglass": "砂時計", "hydrangea": "あじさい", "ice-cream": "アイスクリーム", "ice-skate": "スケート",
            "iced-coffee": "アイスコーヒー", "island": "無人島", "jellyfish": "くらげ", "joystick": "ジョイスティック", "juice": "ジュース",
            "kadomatsu": "門松", "karaoke": "カラオケ", "kettle": "やかん", "key": "鍵", "kimono": "着物", "koala": "コアラ", "lamp": "ランプ",
            "lantern": "ちょうちん", "laptop": "ノートパソコン", "laugh": "大笑い", "leaf": "葉っぱ", "lighthouse": "灯台", "lion": "ライオン",
            "lipstick": "口紅", "list-check": "チェックリスト", "love-letter": "ラブレター", "macaron": "マカロン", "magic-wand": "魔法の杖",
            "manga": "マンガ", "map": "地図", "map-pin": "場所", "maple-leaf": "もみじ", "medal": "メダル", "message-heart": "ハートメッセージ",
            "microscope": "けんび鏡", "monkey": "さる", "moon-stars": "月と星", "motorcycle": "スクーター", "mountain": "山", "mt-fuji": "富士山",
            "mug": "マグカップ", "music": "音楽", "necklace": "ネックレス", "nerd": "めがねの顔", "notebook": "ノート", "octopus": "たこ",
            "okonomiyaki": "お好み焼き", "omurice": "オムライス", "onigiri": "おにぎり", "onsen": "温泉", "origami-crane": "折り鶴", "otter": "カワウソ",
            "owl": "ふくろう", "pagoda": "五重塔", "paint-roller": "ペンキローラー", "palette": "パレット", "palm-tree": "ヤシの木", "pancakes": "パンケーキ",
            "panda": "パンダ", "parfait": "パフェ", "park": "公園", "party-hat": "パーティー帽子", "passport": "パスポート", "paw": "肉球", "peace": "ピース",
            "peach": "もも", "pencil": "鉛筆", "penguin": "ペンギン", "perfume": "香水", "photo-frame": "写真立て", "piano": "ピアノ",
            "picnic-basket": "ピクニックかご", "pig": "ぶた", "piggy-bank": "貯金箱", "pill": "薬", "pizza": "ピザ", "plane": "飛行機", "planet": "土星",
            "playing-card": "トランプ", "popcorn": "ポップコーン", "potted-plant": "観葉植物", "pray": "お願い", "pudding": "プリン", "pumpkin": "かぼちゃ",
            "puzzle": "パズル", "quote": "引用", "rabbit": "うさぎ", "raccoon": "あらいぐま", "rainbow": "虹", "raising-hand": "手を挙げる人",
            "ramen": "ラーメン", "record-player": "レコードプレーヤー", "red-panda": "レッサーパンダ", "restaurant": "レストラン", "rice-bowl": "ごはん",
            "ring": "指輪", "robot": "ロボット", "rocket": "ロケット", "roller-coaster": "ジェットコースター", "rose": "バラ", "running": "走る",
            "sailboat": "ヨット", "sake": "日本酒", "salad": "サラダ", "sandwich": "サンドイッチ", "scissors": "はさみ", "seal": "あざらし",
            "shapes": "図形", "shaved-ice": "かき氷", "sheep": "ひつじ", "shinkansen": "新幹線", "ship": "船", "shooting-star": "流れ星",
            "shopping-bag": "買い物袋", "shower": "シャワー", "shuttlecock": "シャトル", "signpost": "道しるべ", "skateboard": "スケートボード",
            "ski": "スキー", "smartphone": "スマートフォン", "smile": "笑顔", "sneaker": "スニーカー", "snowboard": "スノーボード", "snowflake": "雪の結晶",
            "snowman": "雪だるま", "soba": "そば", "soccer": "サッカー", "sofa": "ソファ", "soup": "スープ", "spaghetti": "スパゲッティ",
            "sparkler": "線香花火", "sparkles": "キラキラ", "squirrel": "りす", "stadium": "スタジアム", "star": "スター", "star-eyes": "わくわく",
            "steak": "ステーキ", "sticky-note": "付箋", "store": "お店", "straw-hat": "麦わら帽子", "strawberry": "いちご", "suitcase": "スーツケース",
            "sun": "太陽", "sunflower": "ひまわり", "sunglasses": "サングラス", "sunset": "夕焼け", "surfboard": "サーフボード", "sushi": "お寿司",
            "swimming": "泳ぐ", "t-shirt": "Tシャツ", "taiyaki": "たい焼き", "takoyaki": "たこ焼き", "target": "目標", "teddy-bear": "くまのぬいぐるみ",
            "telescope": "望遠鏡", "tennis": "テニス", "tent": "テント", "theater": "お面", "thumbs-up": "いいね", "ticket": "チケット", "tiger": "とら",
            "tools": "工具セット", "tooth": "歯", "torii": "鳥居", "tower": "タワー", "train": "電車", "translate": "翻訳", "tree": "木",
            "trophy": "トロフィー", "tropical-fish": "熱帯魚", "tsukimi": "お月見", "tulip": "チューリップ", "turtle": "かめ", "tv": "テレビ",
            "uchiwa": "うちわ", "unicorn": "ユニコーン", "user": "ユーザー", "users": "ユーザー（複数）", "utensils": "食事", "vase": "花びん",
            "volleyball": "バレーボール", "wallet": "財布", "washing-machine": "洗濯機", "watch": "腕時計", "waterfall": "滝",
            "watering-can": "じょうろ", "wave": "波", "wedding-rings": "結婚指輪", "whale": "くじら", "whiskey": "ウイスキー", "wine": "ワイン",
            "wink": "ウインク", "wolf": "おおかみ", "yakitori": "焼き鳥", "yarn": "毛糸", "yen": "円", "yoga-mat": "ヨガマット",
    ]
}
