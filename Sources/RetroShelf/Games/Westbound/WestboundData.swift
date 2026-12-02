import Foundation

/// Static content for Westbound: the trail, its people, items, text and music. All names, places and
/// dialogue are original to this game.
extension Westbound {
    static func L(_ skin: Int, _ hair: Int, _ style: Int, _ hat: Int, _ shirt: Int, _ beard: Bool, _ female: Bool) -> Look {
        Look(skin: skin, hair: hair, style: style, hat: hat, shirt: shirt, beard: beard, female: female)
    }

    static func randomLook(female: Bool) -> Look {
        var l = Look()
        l.female = female
        l.skin = Int.random(in: 0..<skinTones.count)
        l.hair = Int.random(in: 0..<hairColors.count)
        l.shirt = Int.random(in: 0..<shirtColors.count)
        if female {
            l.style = [1, 1, 2, 2, 0].randomElement()!
            l.hat = [0, 2, 2].randomElement()!
        } else {
            l.style = [0, 0, 0, 3].randomElement()!
            l.hat = [0, 1, 1, 3].randomElement()!
            l.beard = Int.random(in: 0..<3) == 0
        }
        return l
    }

    // MARK: Palettes

    static let skinTones: [UInt32] = [C(0xF2CDA8), C(0xE0B088), C(0xC68A5E), C(0x9A6440), C(0x6E4428)]
    static let hairColors: [UInt32] = [C(0x2A1A12), C(0x5A3A22), C(0x9A6A38), C(0xD8B060), C(0xB04A28), C(0xB8B8B8)]
    static let shirtColors: [UInt32] = [C(0x2C5AA0), C(0xA0302A), C(0x3E6B2E), C(0x7A4A8A), C(0x8A6A48), C(0xC8B890)]

    // MARK: The trail

    static let landmarks: [Landmark] = [
        Landmark(name: "Cedar Landing", kind: .town, blurb: "A muddy river town crowded with wagons, all waiting for the spring grass to come up on the plains.", mapX: 292, mapY: 72),
        Landmark(name: "Bluestem River", kind: .river, blurb: "A broad, lazy river lined with cottonwoods. Wagon ruts lead straight down to the water.", mapX: 277, mapY: 64, depth: 2.3, ferry: 6, width: 220),
        Landmark(name: "Fort Ashby", kind: .fort, blurb: "A log stockade and trading post. Soldiers, traders and travelers mingle by the gate.", mapX: 254, mapY: 76),
        Landmark(name: "Saltlick Springs", kind: .springs, blurb: "Warm mineral springs bubble up from the prairie. Bison trails crisscross the flats.", mapX: 233, mapY: 66),
        Landmark(name: "Kettle River", kind: .river, blurb: "A fast, muddy river that swells after every storm upstream. There is no ferry here.", mapX: 213, mapY: 80, depth: 3.0, width: 300),
        Landmark(name: "Lantern Rock", kind: .rock, blurb: "A sandstone tower that glows orange at sunset. Here the trail forks toward Fort Calder or the dry Sandstone Cutoff.", mapX: 191, mapY: 70),
        Landmark(name: "Fort Calder", kind: .fort, blurb: "An adobe-walled fort at the edge of the high plains. Prices climb the farther west you go.", mapX: 168, mapY: 82),
        Landmark(name: "Dry Fork Basin", kind: .basin, blurb: "A cracked, sun-baked basin. Water is scarce and the alkali dust stings the eyes.", mapX: 145, mapY: 66),
        Landmark(name: "Graywater River", kind: .river, blurb: "Cold, gray snowmelt from the high country. Deep in places and swift.", mapX: 124, mapY: 74, depth: 3.6, ferry: 12, width: 380),
        Landmark(name: "Fort Willet", kind: .fort, blurb: "The last fort before the mountains. Traders here sell spare parts at steep prices.", mapX: 102, mapY: 60),
        Landmark(name: "Thunder Pass", kind: .pass, blurb: "A narrow, rocky pass between granite peaks. Below, the trail splits between the river and the toll road.", mapX: 77, mapY: 66),
        Landmark(name: "Raven River", kind: .river, blurb: "A wide river at the foot of the mountains. Local guides run a ferry raft for a fee.", mapX: 54, mapY: 58, depth: 4.1, ferry: 20, width: 520),
        Landmark(name: "Juniper Valley", kind: .valley, blurb: "Green meadows, clear creeks and good soil. Your new home at last.", mapX: 28, mapY: 68),
        Landmark(name: "Timberline Toll Road", kind: .toll, blurb: "A gatehouse and a rough road cut through dark timber. Slow going, but there is no river to cross.", mapX: 54, mapY: 84),
    ]

    static let legs: [Int: Int] = [
        1: 105, 102: 155, 203: 145, 304: 135, 405: 150, 506: 160, 607: 155, 507: 235,
        708: 145, 809: 150, 910: 170, 1011: 160, 1112: 170, 1013: 120, 1312: 260,
    ]
    static func leg(_ a: Int, _ b: Int) -> Int { legs[a * 100 + b] ?? 100 }
    static let defaultPath = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
    static let forkPoints: Set<Int> = [5, 10]
    static let regionOf = [0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 3, 3, 4, 3]

    // MARK: People of the trail

    static let npcs: [[NPC]] = [
        [ // Cedar Landing
            NPC(name: "Mattie Cole", title: "Storekeeper", look: L(0, 1, 2, 2, 4, false, true), lines: [
                "Welcome, welcome! Oxen are out back, flour and bacon on the shelves.",
                "Buy more food than you think you need. The prairie doesn't sell any.",
            ]),
            NPC(name: "Boone Talley", title: "Teamster", look: L(1, 0, 0, 1, 0, true, false), lines: [
                "Six oxen is good. Eight is better. Two is a prayer.",
                "Keep a spare wheel lashed under the bed. You'll thank me out in the basin.",
            ]),
            NPC(name: "Reverend Odell", title: "Preacher", look: L(0, 5, 3, 1, 5, false, false), lines: [
                "The road west is long, friend. Be patient with your oxen and kinder still to your kin.",
                "I've watched many leave in July. Fewer write home about the snow.",
            ]),
        ],
        [ // Bluestem River
            NPC(name: "Silas Reed", title: "Ferryman", look: L(2, 1, 0, 1, 4, true, false), lines: [
                "Six dollars and I'll pole you over. Most days she's gentle enough to ford.",
                "Under three feet, ford her. Over that, you're gambling with your flour.",
            ]),
            NPC(name: "Tommy Reed", title: "Ferryman's Son", look: L(2, 3, 0, 3, 1, false, false), lines: [
                "A wagon tipped here last week. Pa fished a whole barrel of pickles out of the reeds!",
                "If you wait a day after a rain, the river drops some.",
            ]),
        ],
        [ // Fort Ashby
            NPC(name: "Sgt. Hollis Grant", title: "Soldier", look: L(3, 0, 0, 3, 0, false, false), lines: [
                "Keep a steady pace. Folks who push too hard bury their kin beside the trail.",
                "Every season somebody gets lost chasing a shortcut. Stay on the ruts.",
            ]),
            NPC(name: "Clara Bell", title: "Trader", look: L(1, 4, 1, 0, 3, false, true), lines: [
                "Prices run a little higher out here. Freight doesn't haul itself.",
                "Bison grounds ahead. A few good shots will feed you for weeks.",
            ]),
        ],
        [ // Saltlick Springs
            NPC(name: "Old Mose", title: "Scout", look: L(3, 5, 0, 1, 4, true, false), lines: [
                "Don't drink from the warm pools. The cold spring up the draw is sweet.",
                "Bison come to lick the salt here. Hunt while you can. Game thins out farther west.",
            ]),
            NPC(name: "Hannah Frost", title: "Traveler", look: L(0, 3, 2, 2, 2, false, true), lines: [
                "My boy caught a fever last week. A medicine kit pulled him through.",
                "We're resting here two days. The children need it, and so do the oxen.",
            ]),
        ],
        [ // Kettle River
            NPC(name: "Amos Pike", title: "Farmer", look: L(1, 2, 0, 1, 1, true, false), lines: [
                "No ferry here. If she's running deep, wait a day or two for her to drop.",
                "If you float your wagon, steer clear of the rocks and the snags.",
            ]),
            NPC(name: "Lizzie Pike", title: "Farmer", look: L(1, 1, 2, 0, 5, false, true), lines: [
                "We came out three years back and liked this bend of the river too much to leave.",
                "The Kettle swallows a wagon every spring. Mind the current.",
            ]),
        ],
        [ // Lantern Rock
            NPC(name: "Elias Vance", title: "Surveyor", look: L(0, 2, 3, 1, 5, false, false), lines: [
                "Past here the trail forks. The Sandstone Cutoff saves eighty miles, but there's no water to speak of.",
                "The road through Fort Calder is longer, but you can rest and resupply there.",
            ]),
            NPC(name: "Greta Solberg", title: "Traveler", look: L(0, 3, 1, 2, 0, false, true), lines: [
                "We carved our names at the base of the rock. Mother says it's for luck.",
                "Better than a third of the way. The hard part is still ahead, they say.",
            ]),
        ],
        [ // Fort Calder
            NPC(name: "Ignacio Varela", title: "Quartermaster", look: L(2, 0, 0, 3, 2, true, false), lines: [
                "Bring spare wheels and an axle. The basin is hard on wagons.",
                "I trade fair, but prices climb the farther you get from the river towns.",
            ]),
            NPC(name: "Winona Shay", title: "Guide", look: L(3, 0, 1, 0, 4, false, true), lines: [
                "You want to be over Thunder Pass before the snows of October.",
                "Warm clothes, friend. Nights up high freeze the water barrels solid.",
            ]),
        ],
        [ // Dry Fork Basin
            NPC(name: "Judd Carver", title: "Prospector", look: L(1, 5, 3, 1, 4, true, false), lines: [
                "Nothing out here but dust and my claim. There's elk in the hills past the Graywater, though.",
                "Rest your oxen through the worst of the heat. A dead ox pulls nothing.",
            ]),
            NPC(name: "Margaret Owens", title: "Traveler", look: L(0, 2, 2, 2, 3, false, true), lines: [
                "We lost two oxen to the heat crossing the cutoff. Go easy on them.",
                "Ration your water and your patience. Both run short out here.",
            ]),
        ],
        [ // Graywater River
            NPC(name: "Ben Lowry", title: "Ferry Hand", look: L(4, 0, 0, 3, 0, false, false), lines: [
                "This water's cold enough to stop your heart. Ford her only if she's shallow.",
                "Twelve dollars for the ferry. Cheaper than a funeral.",
            ]),
            NPC(name: "Little Sadie", title: "Child", look: L(0, 4, 1, 0, 1, false, true), lines: [
                "My pa says the mountains look close, but they aren't.",
                "I saw a bear yesterday! Well, maybe it was a big dog.",
            ]),
        ],
        [ // Fort Willet
            NPC(name: "Gunnar Holt", title: "Blacksmith", look: L(0, 3, 0, 0, 4, true, false), lines: [
                "I can sell you parts, but they'll cost you. Mountains break wagons.",
                "Below the pass you can take the toll road through the timber, or follow the trail down to the Raven River.",
            ]),
            NPC(name: "Dr. Agnes Moore", title: "Doctor", look: L(1, 5, 2, 0, 5, false, true), lines: [
                "Keep your people warm and fed, and most fevers will pass on their own.",
                "Use a medicine kit at the first sign of sickness. It can save a life.",
            ]),
        ],
        [ // Thunder Pass
            NPC(name: "Nathaniel Bright", title: "Guide", look: L(2, 1, 0, 1, 2, true, false), lines: [
                "Downhill from here. The trail forks below: river crossing or toll road.",
                "The Timberline Toll Road costs twenty-five dollars, but it keeps you out of the Raven.",
            ]),
            NPC(name: "Rose Calloway", title: "Settler", look: L(0, 1, 1, 2, 1, false, true), lines: [
                "We lost a week to snow up here. Keep moving while the sky is clear.",
                "The view from the top makes it all seem worth it, doesn't it?",
            ]),
        ],
        [ // Raven River
            NPC(name: "Orville Dunn", title: "Raft Guide", look: L(3, 2, 0, 1, 0, true, false), lines: [
                "Twenty dollars and I'll get you across dry.",
                "She's wide and she's fast. Don't let pride drown you.",
            ]),
            NPC(name: "Mae Dunn", title: "Fisher", look: L(3, 0, 2, 0, 2, false, true), lines: [
                "The valley's close now. You can smell the pines from here.",
                "We came out for the gold and stayed for the fishing.",
            ]),
        ],
        [ // Juniper Valley
            NPC(name: "Ezekiel Marsh", title: "Land Agent", look: L(0, 5, 3, 1, 5, true, false), lines: [
                "Welcome to Juniper Valley! There's good land along the creek for those who make it.",
            ]),
        ],
        [ // Timberline Toll Road
            NPC(name: "Cornelius Black", title: "Toll Keeper", look: L(1, 0, 0, 1, 5, true, false), lines: [
                "Toll's paid, the road is yours. Mind the stumps and the mud holes.",
                "Slow going through the timber, but there's no river to drown in.",
            ]),
            NPC(name: "Willa Black", title: "Toll Keeper's Daughter", look: L(1, 0, 1, 0, 2, false, true), lines: [
                "Pa built this road with his own two hands. Well, and forty hired men.",
                "If you see a bear, don't run. Just sing loudly. It works for me.",
            ]),
        ],
    ]

    /// Which NPC at a landmark keeps the store.
    static let storekeepers: [Int: Int] = [0: 0, 2: 1, 6: 0, 9: 0]
    static let traderFirst = ["Old", "Cousin", "Brother", "Sister", "Aunt", "Uncle", "Young"]

    // MARK: Party

    static let namePool: [(n: String, f: Bool)] = [
        ("Ada", true), ("Amos", false), ("Bess", true), ("Cal", false), ("Cora", true), ("Dell", false),
        ("Ella", true), ("Ezra", false), ("Faye", true), ("Gus", false), ("Hal", false), ("Hetty", true),
        ("Ida", true), ("Ira", false), ("Jeb", false), ("June", true), ("Lou", false), ("Mae", true),
        ("Ned", false), ("Nell", true), ("Opal", true), ("Otis", false), ("Rose", true), ("Ruth", true),
        ("Sam", false), ("Tess", true), ("Vin", false), ("Wade", false),
    ]

    static let professions: [(name: String, money: Int, mult: Int, perk: String)] = [
        ("Merchant", 1400, 1, "Plenty of money for supplies."),
        ("Blacksmith", 900, 2, "Can fix most breakdowns."),
        ("Doctor", 650, 3, "Sick travelers heal faster."),
    ]

    static let illnesses: [(has: String, short: String, death: String)] = [
        ("a fever", "Fever", "fever"),
        ("a bad cough", "Cough", "a lung fever"),
        ("the chills", "Chills", "exposure"),
        ("a stomach sickness", "Stomach Ill", "stomach sickness"),
        ("a broken arm", "Broken Arm", "an infected wound"),
        ("a sprained ankle", "Sprain", "exhaustion"),
        ("a snakebite", "Snakebite", "snake venom"),
    ]

    static let epitaphs = [
        "Gone ahead to the valley.", "Rest easy by the trail.", "Loved and missed.",
        "Brave to the last.", "May the prairie keep you.", "We carry your name west.",
    ]

    // MARK: Supplies

    static let storeItems: [StoreItem] = [
        StoreItem(g: G.ox, name: "Oxen", step: 1, price: 40, max: 12, unit: "each", info: "Oxen pull the wagon. 6+ keeps a good pace."),
        StoreItem(g: G.food, name: "Food", step: 50, price: 10, max: 2000, unit: "50 lbs", info: "Each traveler eats 1 to 3 lbs a day."),
        StoreItem(g: G.clothes, name: "Clothing", step: 1, price: 10, max: 30, unit: "set", info: "Two sets each keeps everyone warm."),
        StoreItem(g: G.ammo, name: "Bullets", step: 20, price: 2, max: 980, unit: "box of 20", info: "One bullet per shot. Hunting saves food."),
        StoreItem(g: G.wheel, name: "Wagon Wheels", step: 1, price: 10, max: 3, unit: "each", info: "A spare fixes a broken wheel at once."),
        StoreItem(g: G.axle, name: "Wagon Axles", step: 1, price: 10, max: 3, unit: "each", info: "A spare fixes a broken axle at once."),
        StoreItem(g: G.tongue, name: "Wagon Tongues", step: 1, price: 10, max: 3, unit: "each", info: "A spare fixes a broken tongue at once."),
        StoreItem(g: G.meds, name: "Medicine Kits", step: 1, price: 15, max: 6, unit: "each", info: "Used automatically to cut illness short."),
    ]
    static let tradeAmounts: [ClosedRange<Int>] = [1...1, 40...150, 1...3, 20...80, 1...1, 1...1, 1...1, 1...1]

    // MARK: Calendar and weather

    static let monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    static let monthDays = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    static let monthTemp = [22, 28, 42, 54, 64, 74, 82, 80, 70, 56, 40, 28]
    static let wetChance = [0.15, 0.15, 0.3, 0.3, 0.25, 0.18, 0.12, 0.12, 0.15, 0.2, 0.22, 0.2]
    static let departMonths = [2, 3, 4, 5, 6]
    static let monthHints = ["Cold and muddy, but a head start on winter.", "The usual time to set out.",
                             "Good grass and mild weather.", "Hot plains, and the mountains come late.",
                             "Risky. Snow may catch you in the pass."]
    static let paces: [(name: String, factor: Double, cost: Int, info: String)] = [
        ("Steady", 1.0, 0, "About 8 hours a day. Easy on the party."),
        ("Strenuous", 1.3, 2, "Dawn to dusk. Tiring for everyone."),
        ("Grueling", 1.6, 5, "Pushing hard. Health falls fast."),
    ]
    static let rationList: [(name: String, lbs: Int, cost: Int, info: String)] = [
        ("Filling", 3, 0, "Three full meals a day."),
        ("Meager", 2, 1, "Small meals. Hunger wears people down."),
        ("Bare Bones", 1, 3, "Barely enough to live on."),
    ]

    static let groundColors: [(UInt32, UInt32)] = [(C(0x5AB552), C(0x3E8948)), (C(0xC8A764), C(0xA4834A)),
                                                   (C(0x8FA35B), C(0x6B7F45)), (C(0x5E8A4E), C(0x3F6A3A)), (C(0x63C74D), C(0x3E8948))]

    // MARK: Hunting

    static let animalSpec: [(w: Int, h: Int, speed: Double, meat: Int, hp: Int)] = [
        (8, 6, 1.7, 4, 1),      // rabbit
        (6, 5, 2.3, 2, 1),      // quail
        (14, 11, 1.15, 60, 1),  // deer
        (16, 13, 0.95, 140, 2), // elk
        (22, 15, 0.55, 380, 3), // bison
    ]
    static let huntLength = 1800
    static let raftLength = 720

    // MARK: Graves and fame

    static let strangerGraves: [Grave] = [
        Grave(mile: 182, name: "Jonas Pratt", epitaph: "Gone ahead to the valley.", date: "May 9, 1846"),
        Grave(mile: 468, name: "Baby Elsie", epitaph: "A Little Flower On the Prairie.", date: "June 2, 1847"),
        Grave(mile: 642, name: "Cyrus Webb", epitaph: "He never lost the trail.", date: "June 20, 1845"),
        Grave(mile: 978, name: "Prudence Hale", epitaph: "She sang to the oxen.", date: "July 14, 1847"),
        Grave(mile: 1238, name: "The Tobin Twins", epitaph: "Together still.", date: "August 3, 1846"),
        Grave(mile: 1522, name: "Asa Drummond", epitaph: "Caught by the early snow.", date: "October 11, 1845"),
    ]

    static func loadGraves() -> [Grave] {
        guard let d = UserDefaults.standard.data(forKey: "wb.graves"),
              let g = try? JSONDecoder().decode([Grave].self, from: d) else { return [] }
        return g
    }

    static func saveGrave(_ g: Grave) {
        var all = loadGraves()
        all.append(g)
        all = Array(all.suffix(10))
        if let d = try? JSONEncoder().encode(all) { UserDefaults.standard.set(d, forKey: "wb.graves") }
    }

    static let defaultFame: [FameEntry] = [
        FameEntry(name: "Old Hank", score: 7200, rank: "Trail Legend"),
        FameEntry(name: "Mira", score: 5400, rank: "Trail Guide"),
        FameEntry(name: "Josiah", score: 4100, rank: "Trail Guide"),
        FameEntry(name: "Betsy", score: 3000, rank: "Adventurer"),
        FameEntry(name: "Lem", score: 2200, rank: "Settler"),
        FameEntry(name: "Wren", score: 1600, rank: "Settler"),
        FameEntry(name: "Percy", score: 900, rank: "Greenhorn"),
    ]

    static func loadFame() -> [FameEntry] {
        guard let d = UserDefaults.standard.data(forKey: "wb.fame"),
              let f = try? JSONDecoder().decode([FameEntry].self, from: d) else { return defaultFame }
        return f
    }

    static func saveFame(_ f: [FameEntry]) {
        if let d = try? JSONEncoder().encode(f) { UserDefaults.standard.set(d, forKey: "wb.fame") }
    }

    static func rankTitle(_ score: Int) -> String {
        score >= 6000 ? "Trail Legend" : score >= 4000 ? "Trail Guide" : score >= 2500 ? "Adventurer" : score >= 1200 ? "Settler" : "Greenhorn"
    }

    // MARK: Guide

    static let guidePages: [(title: String, icon: Icon, text: String)] = [
        ("The Journey", .wagon, "Lead a party of five from Cedar Landing to Juniper Valley, 1,800 miles to the west. Cross the prairie, a dry basin and the mountains of Thunder Pass before winter closes the way."),
        ("Outfitting", .money, "Buy oxen, food, clothing, bullets, spare wagon parts and medicine before you leave. Forts along the way sell supplies too, at higher prices the farther west you go."),
        ("Health", .medicine, "Pace, rations, weather and clothing all affect your party's health. Sick travelers recover faster when you rest. A medicine kit is used automatically when someone falls ill."),
        ("Rivers", .river, "Ford shallow rivers. Deeper ones are safer by ferry, or caulk the wagon and float it, steering around rocks and logs. Waiting a day may let the water drop."),
        ("The Route", .signpost, "The trail forks twice. The Sandstone Cutoff is shorter but dry. The Timberline Toll Road costs money but avoids the last river. Talk to people at landmarks for advice."),
        ("Hunting", .bison, "Hunt to save food. Move and aim with the D-pad and shoot with A. Bison roam the plains and elk the mountains. Your party can only carry so much meat back to the wagon."),
        ("Scoring", .book, "Your score counts survivors, their health, your leftover supplies and money. Merchants score x1, blacksmiths x2 and doctors x3. The best journeys enter the Hall of Fame."),
    ]

    // MARK: Sound

    typealias T = ChipSynth.Tone
    static let sGun: ChipSynth.SFX = [T(.noise, 4000, 300, 0.18, vol: 0.35, volEnd: 0)]
    static let sHit: ChipSynth.SFX = [T(.square(0.5), 300, 120, 0.12, vol: 0.15, volEnd: 0)]
    static let sCrash: ChipSynth.SFX = [T(.noise, 900, 200, 0.25, vol: 0.3, volEnd: 0.05), T(.square(0.5), 150, 80, 0.15, vol: 0.15, volEnd: 0)]
    static let sSplash: ChipSynth.SFX = [T(.noise, 2400, 900, 0.18, vol: 0.12, volEnd: 0)]
    static let sDeath: ChipSynth.SFX = [T(.triangle, 392, nil, 0.3, vol: 0.3), T(.triangle, 330, nil, 0.3, vol: 0.3), T(.triangle, 262, nil, 0.7, vol: 0.3, volEnd: 0)]
    static let sArrive: ChipSynth.SFX = [T(.square(0.5), 523, nil, 0.1, vol: 0.14), T(.square(0.5), 659, nil, 0.1, vol: 0.14), T(.square(0.5), 784, nil, 0.3, vol: 0.14, volEnd: 0)]
    static let sBuy: ChipSynth.SFX = [T(.square(0.5), 880, 1175, 0.06, vol: 0.12, volEnd: 0.04)]

    static let titleSong = ChipSynth.Song(bpm: 96, stepsPerBeat: 2, tracks: [
        .init(wave: .square(0.25), vol: 0.11, notes: [67, -1, 71, -1, 74, -1, 74, 72, 71, -1, 69, -1, 67, -1, 0, 0,
                                                       69, -1, 71, -1, 72, -1, 76, 74, 72, -1, 71, -1, 69, -1, 0, 0,
                                                       67, -1, 71, -1, 74, -1, 79, 78, 76, -1, 74, -1, 72, -1, 71, 69,
                                                       67, -1, 69, -1, 71, -1, 66, -1, 67, -1, -1, -1, 0, 0, 0, 0]),
        .init(wave: .triangle, vol: 0.24, notes: [43, 0, 50, 0, 43, 0, 50, 0, 43, 0, 50, 0, 43, 0, 50, 0,
                                                  45, 0, 52, 0, 45, 0, 52, 0, 50, 0, 54, 0, 50, 0, 54, 0,
                                                  43, 0, 50, 0, 47, 0, 50, 0, 48, 0, 52, 0, 45, 0, 52, 0,
                                                  50, 0, 54, 0, 50, 0, 54, 0, 43, 0, 50, 0, 43, 0, 0, 0]),
    ])
    static let travelSong = ChipSynth.Song(bpm: 84, stepsPerBeat: 2, tracks: [
        .init(wave: .square(0.5), vol: 0.07, notes: [67, -1, 71, -1, 74, -1, 72, 71, 69, -1, 67, -1, 64, -1, -1, 0,
                                                      62, -1, 67, -1, 71, -1, 69, 67, 66, -1, 69, -1, 67, -1, -1, 0]),
        .init(wave: .triangle, vol: 0.2, notes: [43, 0, 50, 0, 43, 0, 50, 0, 48, 0, 52, 0, 45, 0, 50, 0,
                                                 43, 0, 50, 0, 47, 0, 50, 0, 50, 0, 54, 0, 43, 0, 0, 0]),
        .init(wave: .noise, vol: 0.03, notes: [96, 0, 90, 0], decay: 0.15),
    ])
    static let campSong = ChipSynth.Song(bpm: 66, stepsPerBeat: 2, tracks: [
        .init(wave: .triangle, vol: 0.16, notes: [64, -1, 67, -1, 69, -1, 67, 64, 62, -1, -1, -1, 60, -1, -1, 0,
                                                  64, -1, 67, -1, 72, -1, 71, 69, 67, -1, -1, -1, 0, 0, 0, 0]),
        .init(wave: .sine, vol: 0.14, notes: [48, -1, -1, -1, 55, -1, -1, -1, 53, -1, -1, -1, 48, -1, -1, -1,
                                              48, -1, -1, -1, 57, -1, -1, -1, 55, -1, -1, -1, 48, -1, -1, -1]),
    ])
    static let victorySong = ChipSynth.Song(bpm: 120, stepsPerBeat: 2, tracks: [
        .init(wave: .square(0.25), vol: 0.11, notes: [72, 76, 79, 84, -1, 0, 79, 84, 81, -1, 77, -1, 79, -1, -1, 0,
                                                       74, 77, 81, 86, -1, 0, 84, 83, 84, -1, -1, -1, 0, 0, 0, 0]),
        .init(wave: .triangle, vol: 0.24, notes: [48, 0, 55, 0, 48, 0, 55, 0, 53, 0, 57, 0, 55, 0, 59, 0,
                                                  50, 0, 57, 0, 55, 0, 59, 0, 48, 0, 55, 0, 48, 0, 0, 0]),
    ])
}
