import Foundation

/// Characters, dialogue, quests and the story's triggers.
enum CRStory {
    static let names: [String: String] = [
        "wren": "Wren", "hal": "Hal", "marge": "Marge", "diaz": "Ranger Diaz", "theo": "Theo", "abe": "Old Abe",
        "cal": "Cal", "priya": "Priya", "rosa": "Rosa", "silas": "Silas Crane", "elena": "Elena", "biscuit": "Biscuit", "jonah": "Jonah Reyes",
    ]

    static let looks: [String: CRLook] = {
        var d: [String: CRLook] = [:]
        d["wren"] = CRLook(skin: hexC(0xE8B48E), hair: hexC(0x7A3E22), hairStyle: 4, shirt: hexC(0xC8A86B), shirt2: hexC(0xB09058),
                           pants: hexC(0x3E5233), boots: hexC(0x5A3A24), hat: 1, hatColor: hexC(0x9A7442), eyes: hexC(0x3A5A3A))
        d["hal"] = CRLook(skin: hexC(0x8A5A3C), hair: hexC(0x2A2220), hairStyle: 0, shirt: hexC(0xA8342C), shirt2: hexC(0x2A2A30), pattern: 1,
                          pants: hexC(0x3A4A6A), hat: 2, hatColor: hexC(0x3E6A44), beard: true, beardColor: hexC(0x4A4440))
        d["marge"] = CRLook(skin: hexC(0xF0C8A8), hair: hexC(0xC8C4C0), hairStyle: 2, shirt: hexC(0xB83A32), shirt2: hexC(0x6A1E1A), pattern: 1,
                            pants: hexC(0x4A4A5A), glasses: true, apron: hexC(0xE8E0CC))
        d["diaz"] = CRLook(skin: hexC(0xB07A52), hair: hexC(0x1E1A18), hairStyle: 0, shirt: hexC(0x5E7A4A), shirt2: hexC(0x4A6238),
                           pants: hexC(0x3E4A32), hat: 1, hatColor: hexC(0x8A6A3A), beard: true, beardColor: hexC(0x2A2220))
        d["theo"] = CRLook(skin: hexC(0xD89A6A), hair: hexC(0x3A2418), hairStyle: 5, shirt: hexC(0x3A8AC8), shirt2: hexC(0xF0E8D8), pattern: 2,
                           pants: hexC(0x4A5A8A), hat: 0, kid: true)
        d["abe"] = CRLook(skin: hexC(0xE0B090), hair: hexC(0xE8E4E0), hairStyle: 3, shirt: hexC(0xE8C040), shirt2: hexC(0xC8A030),
                          pants: hexC(0x4A5A6A), hat: 4, hatColor: hexC(0x8A9A6A), beard: true, beardColor: hexC(0xF0ECE8))
        d["cal"] = CRLook(skin: hexC(0xF0C8A8), hair: hexC(0xC8A060), hairStyle: 0, shirt: hexC(0x3A5AA8), shirt2: hexC(0x22305A), pattern: 1,
                          pants: hexC(0x6A6A5A), hat: 3, hatColor: hexC(0xC83A3A))
        d["priya"] = CRLook(skin: hexC(0xB8805A), hair: hexC(0x1E1614), hairStyle: 1, shirt: hexC(0xE87A2A), shirt2: hexC(0xC0601E),
                            pants: hexC(0x2E3A4A), eyes: hexC(0x2A1A12))
        d["rosa"] = CRLook(skin: hexC(0xC89068), hair: hexC(0x4A2A1A), hairStyle: 4, shirt: hexC(0x6A8AB8), shirt2: hexC(0x4A6A98),
                           pants: hexC(0x3A4A7A), apron: hexC(0x8A6A4A), scarf: hexC(0xC84A3A))
        d["silas"] = CRLook(skin: hexC(0xF0D0B8), hair: hexC(0x8A6A3A), hairStyle: 0, shirt: hexC(0xE8E8E0), shirt2: hexC(0xD0D0C8),
                            pants: hexC(0x4A4A50), boots: hexC(0x2A2A2A), hat: 5, hatColor: hexC(0xF0C030), glasses: true, vest: hexC(0xF0E040))
        d["elena"] = CRLook(skin: hexC(0xE0B494), hair: hexC(0x9A948E), hairStyle: 1, shirt: hexC(0x4E6A48), shirt2: hexC(0x3A5236),
                            pants: hexC(0x5A4A3A), scarf: hexC(0xB87A3A), eyes: hexC(0x4A6A7A))
        d["jonah"] = CRLook(skin: hexC(0xC89870), hair: hexC(0x2A1E18), hairStyle: 0, shirt: hexC(0x3A7A8A), shirt2: hexC(0x2A5A6A),
                            pants: hexC(0x5A5040), hat: 2, hatColor: hexC(0xC84A2A), beard: true, beardColor: hexC(0x3A2A20))
        return d
    }()

    static let dayTitles = ["", "Tower Nine", "Pinecrest", "Smoke at the Mill", "The Heartwood", "The Long Summer"]
    static let dayNames = ["", "DAY ONE", "DAY TWO", "DAY THREE", "DAY FOUR", "DAY FIVE"]

    struct Card { let text: String; let choices: [String] }
    static let prologue: [Card] = [
        Card(text: "Summer, 1989.", choices: []),
        Card(text: "You answered an ad in the back of a newspaper.\nSEASONAL FIRE LOOKOUT. No experience necessary.\nMust enjoy solitude.", choices: []),
        Card(text: "Why did you really take the job?", choices: ["To be alone for a while.", "To start over somewhere new.", "Honestly? The pay was decent."]),
        Card(text: "Cinder Ridge National Forest.\nNinety thousand acres of pine, one cold lake,\nand a tower with your name on the clipboard.", choices: []),
        Card(text: "The lookout before you left before the season ended.\nNobody told you why.", choices: []),
    ]

    static let journal: [String] = [
        "",
        "June 14. Third summer in Nine. The lights came back last night, low in the trees out by the Scorch. Not fire. Fire doesn't move against the wind.",
        "June 30. Followed the lights down to Mirror Lake. They don't hurt you if you stay still. They drift along the shore like they're looking for something. I think they're looking for water.",
        "July 9. Rosa says her grandmother called them ashlings: embers that wandered off from an old fire and forgot how to die. Hal laughed at me over the radio. He laughs when he's worried.",
        "July 22. There's a tree past the High Ridge older than anything I've ever seen. The ground around it is warm. The lights all drift toward it, the way moths go to a porch light. Or the way blood goes to a wound.",
        "August 3. Ridgeline Timber is drilling in the Scorch. Every time the drill runs, the old tree's light flickers and more ashlings come. I told the Forest Service. They told me to take a vacation.",
        "August 19. I'm going up to stay with it. Somebody has to keep the Warden asleep. If you're the new lookout at Nine and you're reading this: tell Hal I'm sorry. Tell him the satellites are still up there.",
    ]
}

extension CinderRidge {
    typealias Ln = Line

    func ln(_ who: String, _ text: String, _ act: (() -> Void)? = nil) -> Line { Line(who: who, text: text, choices: [], act: act) }
    func ask(_ who: String, _ text: String, _ choices: [(String, [Line])]) -> Line { Line(who: who, text: text, choices: choices) }

    var dayDone: Bool {
        switch day {
        case 1: return flag("campCleared")
        case 2: return flag("metDiaz") && flag("gotSupplies")
        case 3: return flag("metElena") && flag("canteenFull")
        case 4: return flag("healed")
        default: return true
        }
    }

    // MARK: Objective

    func objective() -> (text: String, target: V2?) {
        let L = CRLayout.self
        if flag("epilogue") && !flag("finalTalk") { return ("Someone's waiting for you at Tower Nine", V2(CRLayout.towerPos.x + 20, CRLayout.towerPos.y + 60)) }
        if flag("postgame") {
            if let next = sideQuests.first(where: { !$0.1 }) { return ("Free roam. Still to do: \(next.0)", nil) }
            return ("Enjoy the rest of the season at Tower Nine.", nil)
        }
        switch day {
        case 1:
            if !flag("arrived") { return ("Hike north up the trail to Lookout Tower Nine", L.towerDoor) }
            if !flag("hal1") { return ("Answer the radio (press \(btn(.y)))", nil) }
            if !has("axe") { return ("Take the axe from the tool locker", nil) }
            if !flag("campTalk") { return ("Check on the campers at Mirror Lake", L.campPos) }
            if !flag("campCleared") { return ("Drive off the ember creatures!", nil) }
            return ("Head back to the tower and get some sleep", L.towerDoor)
        case 2:
            if !flag("hal4") { return ("Answer the radio (press \(btn(.y)))", nil) }
            if !pages.contains(1) { return ("Check the loose floorboard by your bed", nil) }
            if !flag("gotSupplies") { return ("Pick up your supplies at Marge's store in Pinecrest", V2(L.storePos.x, L.storePos.y + 10)) }
            if !flag("metDiaz") { return ("Meet Ranger Diaz at the ranger station", V2(L.stationPos.x, L.stationPos.y + 10)) }
            return ("Head home to the tower and sleep", L.towerDoor)
        case 3:
            if !flag("hal6") { return ("Answer the radio (press \(btn(.y)))", nil) }
            if !flag("millCleared") { return ("Investigate the smoke at the Old Sawmill", L.millPos) }
            if !has("key") { return ("Explore Fernhollow Cave, up the bluff north of the mill", V2(430, CRLayout.cliffY(430) + 40)) }
            if !flag("gateOpen") { return ("Unlock the High Ridge gate, north of your tower", V2(L.gatePos.x, CRLayout.cliffY(L.gatePos.x) + 20)) }
            if !flag("metElena") { return ("Find the cabin on the High Ridge", V2(L.cabinPos.x, L.cabinPos.y + 10)) }
            if !flag("canteenFull") { return ("Fill Elena's canteen at the Moonspring, west along the ridge", L.springPos) }
            return ("Return to your tower and rest", L.towerDoor)
        case 4:
            if !flag("fire") { return ("Answer the radio (press \(btn(.y)))", nil) }
            if !flag("thicketGone") { return ("Douse the ember thicket on the High Ridge", V2(L.thicketPos.x - 20, L.thicketPos.y)) }
            if !flag("wardenDown") { return ("Reach the Heartwood", L.grovePos) }
            if !flag("healed") { return ("Pour the Moonspring water on the Heartwood's roots", L.grovePos) }
            return ("Talk to Hal", nil)
        default:
            return ("Explore", nil)
        }
    }

    // MARK: NPC placement

    func refreshNPCs() {
        var list: [NPC] = []
        func add(_ id: String, _ x: Double, _ y: Double, dir: Int = 0, wander: Double = 0, sit: Bool = false) {
            var n = NPC(id: id, x: x, y: y, dir: dir, home: V2(x, y), wander: wander, tx: x, ty: y)
            n.sit = sit
            list.append(n)
        }
        let L = CRLayout.self
        switch map.id {
        case "world":
            if flag("epilogue") {
                add("hal", 1240, 950, dir: 3)
                add("elena", 1168, 952, dir: 2)
            } else {
                if day <= 2 && !flag("campersGone") { add("cal", L.campPos.x - 6, L.campPos.y + 18, dir: 2); add("priya", L.campPos.x + 34, L.campPos.y + 2, dir: 3) }
                add("abe", 962, 888, dir: 3, sit: true)
                add("theo", 330, 1610, dir: 0, wander: 30)
                if day != 3 || flag("millCleared") { add("rosa", L.millPos.x + 20, L.millPos.y + 18, dir: 0, wander: 24) }
                if (day == 2 || day == 3) { add("silas", L.silasPos.x + 4, L.silasPos.y + 28, dir: 0, wander: 20) }
                if flag("fire") && flag("thicketGone") && !flag("epilogue") {
                    if flag("groveScene") || flag("healed") {
                        add("silas", 1990, 258, dir: 2, sit: true)
                        add("elena", 1968, 290, dir: 2)
                    }
                }
                if flag("biscuitQuest") && !flag("biscuitFound") { var n = NPC(id: "biscuit", x: L.biscuitPos.x, y: L.biscuitPos.y, home: L.biscuitPos, wander: 30, tx: L.biscuitPos.x, ty: L.biscuitPos.y); n.dog = true; list.append(n) }
                if flag("biscuitHome") { var n = NPC(id: "biscuit", x: 350, y: 1618, home: V2(350, 1618), wander: 40, tx: 350, ty: 1618); n.dog = true; list.append(n) }
            }
        case "store": add("marge", 128, 72, dir: 0)
        case "station": add("diaz", 128, 66, dir: 0)
        case "cabin": if !flag("fire") { add("elena", 150, 92, dir: 3, wander: 20) }
        case "mine": if !flag("jonahSaved") { add("jonah", CinderRidge.jonahSpot.x, CinderRidge.jonahSpot.y + 6, dir: 3, sit: true) }
        default: break
        }
        // A dog that's following you comes along everywhere.
        if flag("biscuitFound") && !flag("biscuitHome") {
            var n = NPC(id: "biscuit", x: player.x - 12, y: player.y, home: V2(player.x, player.y), tx: player.x, ty: player.y)
            n.dog = true; n.follow = true
            list.append(n)
        }
        npcs = applyRoutines(list)
    }

    // MARK: Map entry and per-frame story checks

    func onEnterMap() {
        if map.id == "tower" && !flag("arrived") {
            set("arrived")
            showToast("Your radio crackles. Press \(btn(.y)) to answer.")
            radioCall("hal1", hal1())
            save()
        }
        if map.id == "tower" && day == 2 && !flag("hal4") && pendingCall == nil { radioCall("hal4", hal4()) }
        if map.id == "cave" && !flag("caveIntro") {
            set("caveIntro")
            if !lanternOn { lanternOn = true }
            say([ln("wren", "Cold air, and a smell like a snuffed candle. The lantern throws long shadows down the tunnel.")])
        }
        if map.id == "world" && flag("caveKey") && !flag("hal7") && returnPoint != nil && player.y > 380 && player.x < 600 {
            radioCall("hal7", hal7())
        }
        if map.id == "cabin" && !flag("metElena") {
            say(elenaMeeting())
        }
    }

    func storyTick() {
        // Day 1: camp ambush finished
        if flag("campAmbush") && !flag("campCleared") && enemies.isEmpty && newEnemies.isEmpty && map.id == "world" {
            set("campCleared")
            minutes = max(minutes, 19 * 60)
            sfx(CRSound.victory)
            say([
                ln("priya", "What WERE those?!"),
                ln("cal", "We're leaving. Tonight. Right now. I'm not even taking the tent."),
                ln("priya", "Wait. Ranger. Here. We found this in the bushes when we set up. It's got your tower drawn on it."),
                ln("", "Priya hands you a weathered, water-stained page.", { [self] in collectPage(2) }),
                ln("cal", "Good luck up there. Seriously."),
            ]) { [self] in
                set("campersGone")
                radioCall("hal3", hal3())
            }
            updateMusic(force: true)
        }
        // Day 3: smoke at the mill
        if day >= 3 && flag("hal6") && !flag("millAmbush") && map.id == "world" && hypot(player.x - CRLayout.millPos.x, player.y - CRLayout.millPos.y) < 190 {
            set("millAmbush")
            say([ln("wren", "That's not brush smoke. Something's circling the mill...")]) { [self] in
                spawnAmbush([.ashling, .ashling, .cinderfly, .ashling, .ashling], around: V2(CRLayout.millPos.x + 40, CRLayout.millPos.y + 50), radius: 80)
            }
        }
        if flag("millAmbush") && !flag("millCleared") && enemies.isEmpty && newEnemies.isEmpty && map.id == "world" && dialog == nil {
            set("millCleared")
            sfx(CRSound.victory)
            refreshNPCs()
            say(rosaRescue())
        }
        // Biscuit comes home
        if flag("biscuitFound") && !flag("biscuitHome") && map.id == "world", let theo = npcs.first(where: { $0.id == "theo" }),
           hypot(player.x - theo.x, player.y - theo.y) < 70 {
            set("biscuitHome")
            say([
                ln("theo", "BISCUIT!! You found her! You found her!"),
                ln("", "Biscuit bowls Theo over and licks his entire face."),
                ln("theo", "She smells like smoke. Were you guys fighting dragons?"),
                ask("wren", "", [("Something like that.", [ln("theo", "I KNEW it. I'm gonna be a ranger when I grow up.")]),
                                 ("She was very brave.", [ln("theo", "She's the bravest. Mom says she's scared of the vacuum but that's different.")])]),
                ln("theo", "Here. I found this in the creek. It's warm. I think it's magic. You should have it.", { [self] in gainHeartseedQuiet() }),
            ]) { [self] in refreshNPCs() }
        }
        // Back for another try at the Warden after being knocked out
        if flag("groveScene") && !flag("wardenDown") && !bossActive && dialog == nil && fade == nil && map.id == "world"
            && hypot(player.x - CRLayout.grovePos.x, player.y - CRLayout.grovePos.y) < 190 {
            say([ln("elena", "It's still awake! Wren, again. Make it charge into something!")]) { [self] in startBoss() }
        }
        // Day 4: the grove
        if flag("thicketGone") && !flag("groveScene") && map.id == "world" && hypot(player.x - CRLayout.grovePos.x, player.y - CRLayout.grovePos.y) < 210 {
            set("groveScene")
            refreshNPCs()
            say(groveScene()) { [self] in startBoss() }
        }
    }

    func gainHeartseedQuiet() {
        maxHp += 2; hp = maxHp
        sfx(CRSound.fanfare)
        showToast("You got a Heartseed! Max hearts increased.")
    }

    func startBoss() {
        bossActive = true
        var e = makeEnemy(.warden, CRLayout.grovePos.x + 110, CRLayout.grovePos.y + 70)
        e.timer = 90
        if flag("silasConvinced") { e.hp = 19 }
        enemies.append(e)
        shake = 8
        sfx(CRSound.bossRoar)
        burst(e.x, e.y - 30, 60, [hexC(0xF07A2A), hexC(0xFFD060), hexC(0x3A3230)], kind: 1)
        musicKey = ""
        updateMusic(force: true)
    }

    func wardenDefeated() {
        bossActive = false
        set("wardenDown")
        enemies.removeAll { $0.kind == .ashling }
        newEnemies.removeAll()
        rains.removeAll()
        musicKey = ""
        updateMusic(force: true)
        save()
        say([
            ln("", "The Warden staggers. Its antlers gutter like candles, and it folds down into the ash, smaller and smaller, until it's only a glowing coal."),
            ln("elena", "It's falling back asleep. Now, Wren. The water. Pour it on the roots!"),
        ])
    }

    func regionEntered(_ r: String) {
        if r == "The Scorch" && !flag("scorchHint") && day >= 2 {
            set("scorchHint")
            showToast("The ground here is still warm, thirty years after the fire.")
        }
    }

    // MARK: Interactions

    func objectAction(_ o: CRObj) -> (String, () -> Void)? {
        switch o.kind {
        case .sign:
            return ("Read", { [self] in say([ln("sign", o.text)]) })
        case .prop:
            if !o.text.isEmpty { return ("Look", { [self] in say([ln("", o.text)]) }) }
            return nil
        case .chest:
            if o.tag == 1 { return nil }
            return ("Open", { [self] in openChest(o) })
        case .berry:
            if berries[o.id] == day { return nil }
            return ("Pick", { [self] in
                berries[o.id] = day
                o.img = CRSprites.shared.berryEmpty
                hp = min(maxHp, hp + 4)
                sfx(CRSound.heart)
                showToast("Huckleberries! Sweet and tart. (+2 hearts)")
            })
        case .radio:
            return ("Radio", { [self] in useRadio() })
        case .bed:
            return ("Sleep", { [self] in trySleep() })
        case .locker:
            if !has("axe") {
                return ("Open", { [self] in
                    guard flag("hal1") else { say([ln("wren", "A tool locker. I should answer that radio first.")]); return }
                    give("axe")
                    o.img = CRSprites.shared.lockerOpen
                    sfx(CRSound.fanfare)
                    say([ln("", "You got the Ranger's Axe! Press \(btn(.a)) to swing it. It cuts through brambles and tall grass, and it'll keep you safe out there.")]) { [self] in
                        radioCall("hal2", hal2())
                        showToast("Hal's calling again. Press \(btn(.y)).")
                    }
                })
            }
            return ("Look", { [self] in say([ln("", "Spare batteries, a first-aid kit, and a sticky note in someone else's handwriting: 'Don't let Hal talk you into poker.'")]) })
        case .floorboard:
            guard day >= 2 && flag("hal4") && !pages.contains(1) else { return nil }
            return ("Pry up", { [self] in
                o.alive = false
                sfx(CRSound.cut)
                say([ln("", "The board comes up with a squeal. Underneath: dust, a dead moth, and a folded page from a journal.", { [self] in collectPage(1) })]) { [self] in
                    radioCall("hal5", hal5())
                }
            })
        case .finder:
            return ("Fire Finder", { [self] in
                if !flag("finderIntro") {
                    set("finderIntro")
                    say([ln("", "An Osborne Fire Finder: a map of the whole forest under a rotating sight. Somebody penciled a small star far to the northeast, past the ridge. Next to it, one word: 'Heart?'"),
                         ln("", "When you spot smoke, turn the sight until it lines up with the column, then radio the bearing to Hal.")]) { [self] in openFinder() }
                } else { openFinder() }
            })
        case .stove:
            return ("Look", { [self] in say([ln("", "A cast-iron stove. There's a tin of cocoa on top labeled 'EMERGENCY USE ONLY' and it is mostly empty.")]) })
        case .shelf:
            if map.id == "store" { return ("Browse", { [self] in say([ln("", "Canned peaches, mosquito coils, crossword books, fishing line, and one very dusty jar of pickled eggs.")]) }) }
            return ("Browse", { [self] in say([ln("", "Field guides, incident logs, and a binder labeled 'BIGFOOT SIGHTINGS (CRANKS)'. It is very thick.")]) })
        case .desk:
            if map.id == "cabin" {
                if !pages.contains(6) {
                    return ("Look", { [self] in say([ln("", "A desk covered in pressed leaves and sketches of the great tree. A journal page is tucked under a coffee mug.", { [self] in collectPage(6) })]) })
                }
                return ("Look", { [self] in say([ln("", "Dozens of sketches of the same tree, in every season. In the margins, little dots labeled with names: 'Gus', 'Big Marla', 'The Wobbler'. Satellites.")]) })
            }
            return ("Look", { [self] in say([ln("", "A search-and-rescue report: VOSS, ELENA. Status: SUSPENDED. Someone has underlined 'suspended' twice.")]) })
        case .spring:
            if has("canteen") && !flag("canteenFull") {
                return ("Fill", { [self] in
                    set("canteenFull")
                    sfx(CRSound.splash)
                    burst(o.x, o.y - 8, 20, [hexC(0x90E0FF), hexC(0xFFFFFF)], kind: 5)
                    say([ln("", "You fill Elena's canteen. The water glows a faint, cool blue, and the metal stays cold in your hands no matter how long you hold it.")]) { [self] in
                        if day == 3 { say([ln("wren", "Elena said to rest. Tomorrow, the Heartwood.")]) }
                    }
                    save()
                })
            }
            return ("Look", { [self] in say([ln("", "The Moonspring. The pool glows faintly from somewhere deep below, and the air above it feels like the inside of a cool cellar.")]) })
        case .gate:
            if flag("gateOpen") { return nil }
            if has("key") {
                return ("Unlock", { [self] in
                    set("gateOpen")
                    o.img = CRSprites.shared.gateOpen; o.solid = nil
                    sfx(CRSound.unlock)
                    say([ln("", "The old iron key turns with a gritty clunk. The gate to the High Ridge swings open.")])
                    save()
                })
            }
            return ("Look", { [self] in say([ln("", "A padlocked gate across the trail. A rusted sign reads: HIGH RIDGE. NO ENTRY.")]) })
        case .thicket:
            if flag("fire") && flag("canteenFull") {
                return ("Douse", { [self] in douseThicket() })
            }
            return ("Look", { [self] in say([ln("", "A wall of smoldering thorns blocks the trail east. It's too hot to touch, and the axe would just throw sparks.")]) })
        case .heartwood:
            if flag("wardenDown") && !flag("healed") {
                return ("Pour water", { [self] in healHeartwood() })
            }
            if flag("healed") { return ("Look", { [self] in say([ln("", "The Heartwood. Rain drips through leaves the size of your hand, and somewhere inside it, something hums.")]) }) }
            return ("Look", { [self] in say([ln("", "An impossibly old tree. Its bark is split with cracks that glow like coals, and the air around it shimmers with heat.")]) })
        case .campfire:
            return ("Look", { [self] in say([ln("", "A campfire ringed with stones. Still warm.")]) })
        default:
            return extraObjectAction(o)
        }
    }

    func openChest(_ o: CRObj) {
        o.img = CRSprites.shared.chestOpen
        o.tag = 1
        removed.insert(o.id)
        sfx(CRSound.chest)
        switch o.id {
        case "chest.key":
            give("key"); set("caveKey")
            say([ln("", "Inside: an old iron key on a loop of red string, and a journal page wrapped around it.", { [self] in collectPage(4) }),
                 ln("", "You got the Old Iron Key! The tag reads: 'HIGH RIDGE GATE'.")])
        case "chest.lure":
            give("lure")
            say([ln("", "You found a silver fishing lure, scorched but shining. This must be Abe's.")])
        case "chest.page":
            say([ln("", "Tucked in a tin box: another of Elena's pages.", { [self] in collectPage(5) })])
        case "chest.minekey":
            addCount("minekey", 1)
            say([ln("", "You found a small iron key! It looks like it fits the padlocked door back in the brazier room.")])
        case "chest.sling":
            give("slingshot")
            ex.equipped = equippables.firstIndex(of: "slingshot") ?? 0
            sfx(CRSound.fanfare)
            say([ln("", "You got the Slingshot! A miner's old hunting slingshot, still springy. Select it in your item slot and press \(btn(.x)) to fire."),
                 ln("", "It can hit targets and switches you can't reach, and it might just crack a glowing weak spot.")])
        case "chest.mineseed":
            say([ln("", "Wrapped in a miner's handkerchief: a warm, glowing seed.", { [self] in gainHeartseed() })])
        case "chest.minecash":
            say([ln("", "An old payroll tin. Inside, $75 in very old bills. Still spends.", { [self] in addMoney(75) })])
        case "chest.island":
            say([ln("", "A tackle box someone left on the island, with $40 and a tin of premium bait inside.", { [self] in addMoney(40); addCount("bait", 10) })])
        default:
            say([ln("", "Empty.")])
        }
        save()
    }

    func trySleep() {
        if day >= 4 && !flag("postgame") { say([ln("wren", "Sleep? The ridge is on fire.")]); return }
        guard dayDone else {
            let line: String
            switch day {
            case 1: line = flag("campTalk") ? "Not while those things are out there." : "It's the middle of the day. Hal would never let me hear the end of it."
            case 2: line = "I still need to get my supplies and meet Ranger Diaz."
            default: line = "Not yet. There's still too much to do."
            }
            say([ln("wren", line)])
            return
        }
        sfx(CRSound.sleep)
        fade = Fade(dur: 90, action: { [self] in
            day += 1
            minutes = 7 * 60 + 40
            hp = maxHp
            raining = false
            lastHour = -1
            startWeather(fresh: true)
            enterMap("tower", x: 166, y: 112, dir: 0)
            save()
            let idx = min(day, CRStory.dayNames.count - 1)
            if flag("postgame") {
                showToast("A new morning on the ridge.")
            } else {
                showCard(CRStory.dayNames[idx], CRStory.dayTitles[idx]) { [self] in
                    switch day {
                    case 2: radioCall("hal4", hal4())
                    case 3: radioCall("hal6", hal6())
                    case 4: radioCall("hal8", hal8())
                    default: break
                    }
                }
            }
        })
    }

    func douseThicket() {
        set("thicketGone")
        sfx(CRSound.sizzle)
        for o in map.objects where o.kind == .thicket {
            o.alive = false
            burst(o.x, o.y - 14, 30, [hexC(0xE8F0F8), hexC(0xB8C8D0), hexC(0x8A9AA8)], kind: 4)
        }
        say([ln("", "The Moonspring water hisses into the embers. With a long sigh of steam, the thicket collapses into grey ash."),
             ln("", "Strange... the canteen still feels full. Elena did say the spring was unusual.")])
        save()
    }

    func healHeartwood() {
        set("healed")
        raining = true
        minutes = 21 * 60
        sfx(CRSound.heal)
        fade = Fade(dur: 160, action: { [self] in
            refreshObjects()
            enemies.removeAll()
        }, color: hexC(0xFFFFFF))
        say([
            ln("", "You pour the glowing water over the roots. For a moment, nothing happens."),
            ln("", "Then the Heartwood breathes in."),
            ln("elena", "...Listen."),
            ln("silas", "Is that... is that rain?"),
            ln("elena", "It's been holding its breath for thirty years."),
        ]) { [self] in
            musicKey = ""
            updateMusic(force: true)
            pendingCall = nil
            radioSeen.insert("hal9")
            sfx(CRSound.radioOn)
            say(hal9(), radio: true) { [self] in
                save()
                fade = Fade(dur: 120, action: { [self] in
                    set("epilogue")
                    raining = false
                    ex.weather = 0
                    day = 5
                    minutes = 9 * 60
                    enterMap("world", x: 1205, y: 990, dir: 1)
                    showCard("EPILOGUE", "One week later") { }
                })
            }
        }
    }

    // MARK: Talking

    func talkTo(_ id: String) {
        faceNPC(id)
        switch id {
        case "cal", "priya": talkCampers(id)
        case "abe": if !talkAbeExtra() { talkAbe() }
        case "theo": talkTheo()
        case "marge": if !talkMargeExtra() { talkMarge() }
        case "diaz": if !talkDiazExtra() { talkDiaz() }
        case "jonah": talkJonah()
        case "rosa": talkRosa()
        case "silas": if !talkSilasExtra() { talkSilas() }
        case "elena": talkElena()
        case "hal": talkHalEpilogue()
        case "biscuit": talkBiscuit()
        default: break
        }
    }

    func talkCampers(_ id: String) {
        if flag("campTalk") {
            say([ln(id, id == "cal" ? "Is it gone? Is it gone-gone?" : "I've been camping since I was six. Nothing like this has ever happened.")])
            return
        }
        guard flag("hal2") else {
            say([ln(id, id == "cal" ? "Oh, hey. You new around here? Nice hat." : "Morning! Beautiful out here, right?")])
            return
        }
        set("campTalk")
        say([
            ln("cal", "Whoa, hey. A ranger. We weren't doing anything, I swear."),
            ask("wren", "", [
                ("Somebody saw fireworks.", [ln("cal", "Fireworks? Dude, no. We don't even have matches that work.")]),
                ("Relax. Just checking in.", [ln("cal", "Oh. Cool. Cool cool cool.")]),
            ]),
            ln("priya", "Those weren't fireworks. They were lights. Little orange lights, floating between the trees."),
            ln("cal", "And then something took our cooler. Something small. It was smoking, like a little coal with legs."),
            ln("priya", "It went that way, toward the... Cal."),
            ln("cal", "What?"),
            ln("priya", "Cal, they're back.", { [self] in
                minutes = max(minutes, 17.5 * 60)
                set("campAmbush")
                spawnAmbush([.ashling, .ashling, .ashling], around: CRLayout.campPos, radius: 64)
                updateMusic(force: true)
            }),
        ])
    }

    func talkAbe() {
        if has("lure") && !flag("lureHome") {
            set("lureHome")
            items.remove("lure")
            say([
                ln("abe", "Well, I'll be. Is that... that's her! My lucky lure!"),
                ln("abe", "Caught a nine-pound trout on this in '61. Your Hal says it was five pounds. Hal wasn't born yet."),
                ln("abe", "Here. Fair's fair. Found this in the reeds last spring. Warm as a biscuit, never cools down. Figured it was the forest's business, but I reckon you're the forest's business now.", { [self] in gainHeartseedQuiet() }),
            ])
            return
        }
        if day >= 2 && !flag("lureQuest") {
            set("lureQuest")
            say([
                ln("abe", "Mornin', ranger. Don't mind me. Just me and the lake, same as every day for forty years."),
                ln("abe", "Lost my lucky lure, though. Silver one. A glowing moth flew right off with it, if you can believe that. Headed north, toward the bluffs."),
                ask("wren", "", [
                    ("A glowing moth?", [ln("abe", "I'm old, ranger, I'm not blind. Lit up like a porch light. If you ever find that lure, I'd be grateful.")]),
                    ("I'll keep an eye out.", [ln("abe", "Appreciate it. She's caught more fish than I have.")]),
                ]),
            ])
            return
        }
        let lines = [
            "The lake's been warm this summer. Too warm. The trout are sulking down deep.",
            "Elena used to sit right here with me. Didn't fish. Just watched the ridge.",
            "You hear that? Loon. Means rain's coming. Eventually. Somewhere.",
            "Forty years I've fished this lake, and the only thing I ever learned is the fish don't care how long you've been fishing.",
        ]
        if flag("healed") { say([ln("abe", "Fish are biting again. Funny how that works, after a good rain.")]); return }
        say([ln("abe", lines[(t / 300) % lines.count])])
    }

    func talkTheo() {
        if flag("biscuitHome") { say([ln("theo", "Biscuit and me are gonna guard the whole town now. Grrr.")]); return }
        if flag("biscuitFound") { say([ln("theo", "BISCUIT! Bring her here! Bring her here!")]); return }
        if day >= 2 && !flag("biscuitQuest") {
            set("biscuitQuest")
            refreshNPCs()
            say([
                ln("theo", "Are you a real ranger? With a real badge?"),
                ln("theo", "Can you find my dog? Her name is Biscuit. She chased a glowing squirrel into the woods and she didn't come back."),
                ask("wren", "", [
                    ("A glowing squirrel?", [ln("theo", "It was ON FIRE but it wasn't burning. Mom says I make stuff up. I don't make stuff up.")]),
                    ("I'll find her.", [ln("theo", "Promise? Pinky promise? ...Rangers can't pinky promise. That's okay.")]),
                ]),
                ln("theo", "She went east, way past the big tower road. She's brown and she likes when you scratch her ears."),
            ])
            return
        }
        if day >= 2 { say([ln("theo", "Biscuit went east! Past the tower road! Please hurry!")]); return }
        say([ln("theo", "My dog Biscuit can catch a frisbee AND a squirrel. Not at the same time.")])
    }

    func talkBiscuit() {
        if flag("biscuitHome") { say([ln("", "Biscuit wags so hard her whole back end wiggles.")]); return }
        if !flag("biscuitFound") {
            set("biscuitFound")
            sfx(CRSound.bark)
            refreshNPCs()
            say([ln("", "A muddy brown dog with singed whiskers. She sniffs your hand, then sits on your boot like she's decided you belong to her."),
                 ln("wren", "You must be Biscuit. Come on, girl. Let's get you home.")]) { [self] in radioCall("halDog", [
                    ln("hal", "Nine, is that... are you breathing hard into the radio or is there a dog?"),
                    ask("wren", "", [("Found Theo's dog.", [ln("hal", "Biscuit! That dog has escaped from Pinecrest more times than I've had hot meals. Take her home, hero.")]),
                                     ("It's a dog.", [ln("hal", "A dog. Okay. Good. I was worried it was a very enthusiastic bear.")])]),
                 ]) }
            return
        }
        sfx(CRSound.bark)
        say([ln("", "Biscuit leans her whole weight against your leg. Good dog.")])
    }

    func talkMarge() {
        if day == 1 { say([ln("marge", "Welcome in, hon! Supplies for the new lookout don't come up till tomorrow. Come back then.")]); return }
        if !flag("gotSupplies") {
            set("gotSupplies")
            say([
                ln("marge", "Well, look at you! The new lookout. You're Wren? I'm Marge. I've been holding your crate since Tuesday."),
                ln("marge", "Canned beans, coffee, batteries, and a pie. The pie is not on the Forest Service's list. The pie is from me."),
                ln("", "You got a supply crate. It'll be waiting at your tower."),
                ask("wren", "", [
                    ("Did you know Elena?", [
                        ln("marge", "Everybody knew Elena. Came in every Sunday for coffee and a crossword book. Did 'em in pen."),
                        ln("marge", "Last time I saw her, she bought six gallons of water and a box of candles. Said she was going somewhere she'd be needed."),
                    ]),
                    ("Thanks, Marge.", [ln("marge", "Don't thank me. Eat the pie.")]),
                ]),
                ln("marge", "Oh, and Ranger Diaz wants to see you. Station's just across the square."),
            ])
            save()
            return
        }
        let lines = flag("healed") ? ["Rained all night! My tomatoes nearly fainted from joy.", "Hal came through town yesterday. Bought every pie I had. Said they were 'for the lookouts.' Hmph."]
            : ["Pie's rhubarb this week. Don't make a face.", "If you see Abe, tell him he owes me for three jars of bait.", "Hal radios in his grocery list every Thursday. Same list for eleven years."]
        say([ln("marge", lines[(t / 240) % lines.count])])
    }

    func talkDiaz() {
        if !flag("gotSupplies") && !flag("metDiaz") && day >= 2 { say([ln("diaz", "Ranger Wren. Grab your supplies from Marge first, then we'll talk.")]); return }
        if day >= 2 && !flag("metDiaz") {
            set("metDiaz")
            say([
                ln("diaz", "Wren. Good. Sit, if you want. The chair wobbles."),
                ln("diaz", "I'll be straight with you. Your tower's previous lookout, Elena Voss, went missing last August. We searched two weeks. Nothing."),
                ask("wren", "", [
                    ("Hal told me.", [ln("diaz", "Did he. Then he told you more than he's told me in a year. He took it hard.")]),
                    ("What do you think happened?", [ln("diaz", "Officially? She got lost. Unofficially... Elena knew that ridge better than anyone alive. She didn't get lost.")]),
                ]),
                ln("diaz", "Second thing. Ridgeline Timber has a surveyor out in the Scorch, east of your tower. Silas Crane. Their permits say 'soil samples.'"),
                ln("diaz", "I don't trust permits that use quotation marks. Keep an eye on him."),
                ln("diaz", "And Wren... folks have been calling in about lights in the woods. If you see anything, you tell me first. Not the newspaper."),
            ])
            save()
            return
        }
        if flag("healed") { say([ln("diaz", "Ridgeline pulled their permits this morning. Silas testified. The High Ridge is getting protected status. ...Good work, Ranger.")]); return }
        say([ln("diaz", "Stay sharp out there, Wren. And drink water. Half my rescues are people who forgot to drink water.")])
    }

    func rosaRescue() -> [Line] {
        [
            ln("rosa", "Is... is it over? Oh, thank heavens. They had me holed up in the mill all night."),
            ln("rosa", "You're the new lookout. Elena told me someone would come. She always said 'someone', never 'if'."),
            ln("rosa", "My grandmother called those things ashlings. Embers that wandered off from the old fire and forgot how to die."),
            ln("rosa", "Elena left this with me. Said, 'Rosa, when somebody comes asking about the lights, give them my lantern.'"),
            ln("", "You got Elena's Lantern! Press \(btn(.x)) to light it. It'll keep the dark at bay.", { [self] in
                give("lantern"); sfx(CRSound.fanfare)
            }),
            ln("rosa", "And this. She dropped it here the last time she came by.", { [self] in collectPage(3) }),
            ln("rosa", "She used to go up to Fernhollow Cave, up the bluff trail north of here. Said the cave 'breathes' near the old tree's roots."),
            ln("rosa", "If you're looking for her, that's where I'd start."),
        ]
    }

    func talkRosa() {
        if day == 3 && !flag("millCleared") { return }
        if !flag("millCleared") {
            say([ln("rosa", day == 1 ? "Mill's been closed since '79. I keep the wheel turning anyway. Somebody should." : "You're the new lookout? Hal talks about you. Well, he talks about everything.")])
            return
        }
        if flag("healed") { say([ln("rosa", "Elena came by. She looks well. Thinner. Happier. She cried at my coffee. My coffee is not that good.")]); return }
        say([ln("rosa", "Fernhollow's north, up the bluff. Keep that lantern lit. The dark in there is the hungry kind.")])
    }

    func talkSilas() {
        if flag("fire") {
            say([ln("silas", flag("healed") ? "I'm telling them everything. The drilling, all of it. I'm done with Ridgeline." : "I didn't mean to. I swear I didn't mean to.")])
            return
        }
        if !flag("metSilas") {
            set("metSilas")
            say([
                ln("silas", "Oh! A ranger. Silas Crane, Ridgeline Timber. Everything here's permitted, I promise. I have the paperwork. Lots of paperwork."),
                ask("wren", "", [
                    ("What are you drilling for?", [ln("silas", "Soil samples! Purely soil. Very boring soil. Although... the cores from near the ridge come up warm. Like, hot-coffee warm. Probably geothermal.")]),
                    ("Seen any strange lights?", [ln("silas", "Lights? No. Ha. No. Well. Maybe. They follow me around after the drill runs. I've started sleeping in the truck.")]),
                ]),
                ln("silas", "Look, I just want to finish this survey and go home. This forest gives me the creeps."),
            ])
            return
        }
        say([ln("silas", "If my boss calls, I'm 'making excellent progress'. That's what you tell him.")])
    }

    func elenaMeeting() -> [Line] {
        [
            ln("elena", "...So. You found the key. And Rosa gave you my lantern, didn't she."),
            ask("wren", "", [
                ("Everyone thinks you're dead.", [ln("elena", "I know. It was easier than explaining.")]),
                ("You're Elena.", [ln("elena", "I was. I think I still am, mostly.")]),
                ("Hal's been worried sick.", [ln("elena", "Hal. Is he still talking to himself on channel two? ...Don't answer that. Of course he is.")]),
            ]),
            ln("elena", "Sit. I'll tell you, and you can decide if I'm crazy."),
            ln("elena", "There's a tree past the ridge. The Heartwood. It's older than the mountains have names. Last summer, Ridgeline drilled into its roots."),
            ln("elena", "Ever since, it runs a fever. The ashlings are the fever: embers shaking loose. And underneath, something the old fire left behind is waking up. I call it the Warden."),
            ln("elena", "I've been keeping it calm. Mostly by sitting with it. Singing, sometimes."),
            ask("wren", "", [
                ("I'm not laughing.", [ln("elena", "You're kind. Hal would be laughing. Then he'd come sit with it too.")]),
                ("Singing?", [ln("elena", "It likes Patsy Cline. Don't ask me how I know.")]),
            ]),
            ln("elena", "It's waking anyway. If it wakes all the way, the Scorch burns again. This time it won't stop at the ridge."),
            ln("elena", "The only thing that cools the Heartwood is water from the Moonspring, west along the ridge. Take my canteen.", { [self] in
                give("canteen"); set("metElena"); sfx(CRSound.fanfare)
            }),
            ln("", "You got Elena's Canteen. It's empty. Fill it at the Moonspring."),
            ln("elena", "Fill it, then go home and rest. Tomorrow we go to the Heartwood together."),
            ln("elena", "And Wren... don't tell Hal. Not yet. I want to tell him myself."),
        ]
    }

    func talkElena() {
        if flag("healed") && !flag("epilogue") { say([ln("elena", "Look at it. I'd forgotten what it looked like healthy. I think I'd forgotten what I looked like healthy.")]); return }
        if flag("epilogue") {
            say([ln("elena", "Hal's been showing me the new satellites. Apparently he named one after you. It's very small and very stubborn.")])
            return
        }
        if map.id == "cabin" {
            say([ln("elena", flag("canteenFull") ? "You filled it. Good. Now rest, Wren. Tomorrow." : "The Moonspring is west along the ridge, past the big rocks. The water glows. You can't miss it.")])
            return
        }
        say([ln("elena", "Keep the Warden busy. When it charges into something, it's stunned. That's your chance!")])
    }

    func groveScene() -> [Line] {
        if flag("silasConvinced") { return groveSceneConvinced() }
        return [
            ln("silas", "Ranger! Thank God! They were everywhere, those things, so I lit a road flare to scare them off and the whole slope just went up!"),
            ln("elena", "You lit a flare. Next to the Heartwood."),
            ln("silas", "I didn't know! Nobody told me trees could... what is THAT?"),
            ln("", "The ground splits open in a spray of embers. Something huge unfolds from the ash: a stag of charred bark with antlers of living flame."),
            ln("elena", "The Warden. Wren, keep it busy! When it charges into something, it's stunned. That's your chance! Watch the ground for falling embers!"),
        ]
    }

    func talkHalEpilogue() {
        guard !flag("finalTalk") else {
            say([ln("hal", "Go on, Nine. Your tower's waiting. I'll be on channel two.")])
            return
        }
        set("finalTalk")
        say([
            ln("hal", "So. You're Wren."),
            ln("hal", "You're shorter than you sound."),
            ask("wren", "", [
                ("You're exactly how you sound.", [ln("hal", "Handsome and wise? Thank you.")]),
                ("Hi, Hal.", [ln("hal", "Hi yourself.")]),
            ]),
            ln("hal", "I figured I'd hike over and say thank you in person. Turns out the hike to Nine is brutal. Elena never mentioned that."),
            ln("elena", "I mentioned it constantly."),
            ln("hal", "Ridgeline pulled out. Silas testified to the Forest Service. The whole High Ridge is getting protected status."),
            ln("hal", why()),
        ] + halBondLines() + [
            ln("hal", "Season's not over, though. Nine still needs a lookout."),
            ask("wren", "", [
                ("I'm not going anywhere.", [ln("hal", "Good. That's... yeah. Good.")]),
                ("Someone has to watch for smoke.", [ln("hal", "And report smoke. And not become smoke. You were listening!")]),
            ]),
            ln("hal", "I'll see you on channel two, Nine."),
        ]) { [self] in
            set("postgame")
            endingCache = buildEndingLines()
            save()
            setMode(.ending)
            wantMusic = "ending"
        }
    }

    func why() -> String {
        if flag("why0") { return "You told the agency you came out here to be alone. How's that working out for you?" }
        if flag("why1") { return "You came out here to start over, right? I'd say you did. Whole forest did, actually." }
        return "And I hear the pay's decent. You should ask for a raise. Tell 'em Hal said so."
    }

    // MARK: Radio conversations

    func hal1() -> [Line] {
        [
            ln("hal", "Lookout Nine, this is Tower Four. Anybody home?"),
            ask("wren", "", [
                ("Wren here. Made it.", [ln("hal", "Ha! A voice. You have no idea how nice that is. I'm Hal. Tower Four, way out east. Eleven summers and counting.", { [self] in ex.bond += 1 })]),
                ("Who is this?", [ln("hal", "Hal Okafor, Tower Four. Your nearest neighbor, if you count six miles of trees as neighborly.")]),
                ("...", [ln("hal", "Okay, either you're the strong silent type or the radio's busted. Let's assume strong and silent. I'm Hal. Tower Four.")]),
            ]),
            ln("hal", "Welcome to Cinder Ridge. The rules are simple: watch for smoke, report smoke, don't become smoke."),
            ln("hal", "There's a tool locker in your cab. Grab the axe. Trails up here get choked with bramble faster than you'd believe.", { [self] in set("hal1") }),
        ]
    }

    func hal2() -> [Line] {
        [
            ln("hal", "Got the axe? Good. Now, first official duty."),
            ln("hal", "Somebody's camping at Mirror Lake, west of you. I saw fireworks over there last night. Fireworks. In a fire zone."),
            ask("wren", "", [
                ("On it.", [ln("hal", "Look at you. A natural.")]),
                ("Can't you do it?", [ln("hal", "I'm six miles away and my knees are forty-eight years old. Go be a stern authority figure.")]),
            ]),
            ln("hal", "Follow the trail west from your tower. You might have to hack through some bramble. That's what the axe is for.", { [self] in set("hal2") }),
        ]
    }

    func hal3() -> [Line] {
        [
            ln("hal", "Nine? Nine, what's going on over there? I heard... I don't know what I heard."),
            ask("wren", "", [
                ("Little burning creatures attacked us.", [ln("hal", "Burning creatures. Okay. Okay. You sound serious, which is worse.")]),
                ("Nothing I can explain over the radio.", [ln("hal", "That is the least comforting sentence anyone has ever said to me.")]),
            ]),
            ln("hal", "Look, it's getting dark. Head back to your tower and lock up. We'll figure it out in the morning."),
            ln("hal", "And Wren? Nice work. Seriously.", { [self] in set("hal3") }),
        ]
    }

    func hal4() -> [Line] {
        [
            ln("hal", "Morning, Nine. Sleep okay?"),
            ask("wren", "", [
                ("Like a rock.", [ln("hal", "Must be nice. I dreamed about little burning raccoons all night. Thanks for that.")]),
                ("Not really.", [ln("hal", "Yeah. Me neither. I kept looking out the window toward your side of the ridge.")]),
            ]),
            ln("hal", "Hey, before you head out. Your floor creaks by the bed, right? Elena used to complain about that board. Said she kept things under it."),
            ask("wren", "", [("Elena?", [ln("hal", "...The lookout before you. Just check under the board.")])]),
            ln("hal", "Go on. I'll wait.", { [self] in set("hal4") }),
        ]
    }

    func hal5() -> [Line] {
        [
            ln("hal", "Find anything?"),
            ask("wren", "", [("A page from a journal.", [ln("hal", "...That's her handwriting. I'd know it anywhere. She wrote her sevens like little lightning bolts.")])]),
            ln("hal", "Elena walked off one night last August. Left the radio on and the door open. Search and rescue looked for two weeks."),
            ln("hal", "I'm sorry. I should've told you on day one. It's not exactly a fun welcome speech."),
            ask("wren", "", [
                ("You could've told me.", [ln("hal", "I know. I'm telling you now. That's the best I've got.")]),
                ("Were you two close?", [ln("hal", "Three summers on the radio. She named the satellites. I'd tell her she was wrong. We were... yeah. We were close.", { [self] in ex.bond += 1 })]),
            ]),
            ln("hal", "Anyway. Marge at the general store in Pinecrest has your supply crate. And Ranger Diaz wants to meet you. Town's southwest, past the lake."),
        ]
    }

    func hal6() -> [Line] {
        [
            ln("hal", "Nine. Smoke. West of you, by the old sawmill. Thin, gray, low to the ground."),
            ln("hal", "Could be Rosa burning brush. Could be... well. Could be your little friends."),
            ask("wren", "", [
                ("I'll go look.", [ln("hal", "Take the axe. And Wren? Don't be a hero. Be a lookout who comes home.")]),
                ("Why is it always me?", [ln("hal", "Because I'm six miles away and you're the one with the cool hat.")]),
            ]),
            ln("hal", "The mill's northwest of the lake, follow the creek.", { [self] in set("hal6") }),
        ]
    }

    func hal7() -> [Line] {
        [
            ln("hal", "Nine, you were off the air for a while. I was about to start worrying. Out loud."),
            ask("wren", "", [("I found a key. 'High Ridge Gate.'", [ln("hal", "...The High Ridge. There's a gate on the trail north of your tower. Forest Service locked it years ago.")])]),
            ln("hal", "Only person who ever went up there was Elena."),
            ln("hal", "Wren. If you go up there... radio me. Please.", { [self] in set("hal7") }),
        ]
    }

    func hal8() -> [Line] {
        [
            ln("hal", "Morning, Nine. You were quiet on the radio last night."),
            ask("wren", "", [
                ("Long day.", [ln("hal", "They're all long days up here. That's the selling point.")]),
                ("Hal, why do you stay out here?", [
                    ln("hal", "...You really want to know?", { [self] in ex.bond += 1 }),
                    ln("hal", "Eleven summers. My wife used to say I loved the forest more than her. She was wrong. But not by much."),
                    ln("hal", "When she passed... this was the only place that still made sense."),
                ]),
            ]),
            ln("hal", "Sorry. You didn't sign up for my sad stories."),
            ask("wren", "", [
                ("I don't mind. Really.", [ln("hal", "...Yeah. Okay. Thanks, Nine.", { [self] in ex.bond += 1 })]),
                ("That's what the radio's for.", [ln("hal", "Ha. That's what Elena used to say.")]),
            ]),
            ln("hal", "...Hey. Wren. Look east. Out your window. Tell me that's a sunset."),
            ln("wren", "Hal. It's ten in the morning."),
            ln("hal", "It's coming from the High Ridge. Big column. Orange at the base. Something's burning by the old grove.", { [self] in
                set("fire")
                minutes = 18.6 * 60
                shake = 4
                sfx(CRSound.bossRoar)
            }),
            ln("hal", "I'm calling it in. The crews are hours out. You... you be careful. You hear me? You come back."),
            ln("wren", "The Moonspring water. The thicket on the ridge. Elena's waiting at the Heartwood. I have to go."),
        ]
    }

    func hal9() -> [Line] {
        [
            ln("hal", "WREN. Wren, it's raining. It's raining on the fire. It's raining on my tower. It's raining on EVERYTHING."),
            ask("wren", "", [
                ("We did it, Hal.", [ln("hal", "'We'? Who's 'we'?")]),
                ("There's someone here who wants to talk to you.", [ln("hal", "Who? Is it the surveyor? Tell him I'm going to...")]),
            ]),
            ln("elena", "Hi, Hal."),
            ln("hal", "..."),
            ln("hal", "...Elena?"),
            ln("elena", "Are you still naming the satellites?"),
            ln("hal", "I... I kept them for you. All of them. I didn't know what else to do."),
            ln("elena", "I'm sorry I left. I'll explain everything. Come up to Nine next week. Bring pie."),
            ln("hal", "...Yeah. Yeah, okay. I'll bring pie."),
        ]
    }

    /// What Hal says when you call him yourself.
    func radioChat() -> [Line] {
        if map.id == "cave" {
            return [ln("wren", "Hal, I'm in the cave."), ln("hal", "...You're breaking... up... careful... dark..."), ln("", "Nothing but static.")]
        }
        let topics: [(String, Bool, [Line])] = [
            ("chat.trail", map.id == "world" && lastRegion == "Cinder Ridge Trailhead",
             [ln("wren", "Hal, I'm at the trailhead."), ln("hal", "Your truck still running? The last lookout's truck got eaten by a marmot. Partially.")]),
            ("chat.lake", lastRegion == "Mirror Lake",
             [ln("wren", "Mirror Lake is beautiful."), ln("hal", "Isn't it? On still mornings you can see the whole ridge in it, upside down. Elena used to say it was the forest checking its hair.")]),
            ("chat.town", lastRegion == "Pinecrest",
             [ln("wren", "I'm in Pinecrest."), ln("hal", "Get the pie. Whatever pie Marge has. Don't argue with me about this.")]),
            ("chat.mill", lastRegion == "The Old Sawmill",
             [ln("wren", "I'm at the old mill."), ln("hal", "That mill's been closed since '79. Rosa keeps the wheel turning anyway. Says it makes her feel like the river's still working for somebody.")]),
            ("chat.scorch", lastRegion == "The Scorch",
             [ln("wren", "I'm in the burn area."), ln("hal", "The Scorch. The fire of '58. Three weeks to put out, and the ground still hasn't forgiven anybody. Watch your step.")]),
            ("chat.silas", lastRegion == "Ridgeline Survey Camp",
             [ln("wren", "There's a survey camp out here. Ridgeline Timber."), ln("hal", "Ridgeline. Great. They've been trying to log that ridge for ten years. Don't let him charm you. He's got a clipboard.")]),
            ("chat.spring", lastRegion == "Moonspring",
             [ln("wren", "Hal, there's a spring up here that glows."),
              ask("hal", "...Glows? Wren, have you been eating the mushrooms?", [("No!", [ln("hal", "Okay. Okay. Glowing spring. Adding it to the list of things I'm not thinking about.")]),
                                                                               ("Maybe a little.", [ln("hal", "Don't eat the mushrooms, Wren.")])])]),
            ("chat.hal", lastRegion == "Tower Four",
             [ln("wren", "Hal, I'm at your tower."), ln("hal", "You're WHAT? Don't look in the window, it's a disaster in there. ...Wait. I'm out on the east patrol. Of course you visit the one day I'm not home.")]),
            ("chat.ridge", lastRegion == "The High Ridge",
             [ln("wren", "I'm up on the High Ridge."), ln("hal", "Elena's ridge. ...What's it like up there?"), ln("wren", "Quiet. Like it's listening."), ln("hal", "Yeah. That sounds like her ridge.")]),
            ("chat.heart", lastRegion == "The Heartwood",
             [ln("wren", "Hal, there's a tree here bigger than your tower."), ln("hal", "The Heartwood? That's an old-timer's story. ...I didn't think it was real.")]),
            ("chat.night", isNight && map.id == "world",
             [ln("wren", "You still up?"), ln("hal", "Always. Look up. Out here you can see the satellites moving. Elena used to name them. That bright one, going north? She called him Gus.")]),
            ("chat.weather.\(day)", ex.weather != 0 && map.id == "world" && !(flag("fire") && !flag("healed")),
             [ln("wren", ["", "Foggy out here.", "It's pouring.", "Lightning's getting close."][min(3, ex.weather)]),
              ln("hal", ["", "Fog's the worst for spotting. You can't see smoke through soup. Give it till noon.",
                         "Rain days are the best days. Nothing burns, the fish bite, and I get to read.",
                         "Count the seconds between the flash and the thunder. And watch where the strikes land. That's where the smoke'll come from."][min(3, ex.weather)])]),
            ("chat.fire", flag("fire") && !flag("healed"),
             [ln("wren", "Hal, I'm heading for the fire."), ln("hal", "I know. I hate it. Go. Talk to me the whole way if you want.")]),
        ]
        for (id, ok, lines) in topics where ok && !radioSeen.contains(id) {
            radioSeen.insert(id)
            return lines
        }
        let obj = objective().text
        let flavor = [
            "You've got this, Nine.", "I'd come help, but my tower would get lonely.", "Report back when you can.",
            "Don't forget to drink water. Diaz will check.", "I believe in you. Mostly.",
        ]
        if flag("postgame") {
            return [ln("wren", "Checking in."), ln("hal", ["Quiet day on the ridge. The best kind.", "Elena says hi. She also says I talk too much on the radio. Rude.", "Saw a bald eagle this morning. Named it after you. It looked annoyed."][(t / 200) % 3])]
        }
        return [ln("wren", "Hal, what's next?"), ln("hal", "\(obj). \(flavor[(t / 100) % flavor.count])")]
    }

    // MARK: Ending

    static let endingLines = [
        "Summer ended in October, the way it always does up there: slowly, then all at once.",
        "The Heartwood kept its leaves until the first snow.",
        "Elena came down from the ridge. Hal brought pie. It was rhubarb. Nobody made a face.",
        "Some nights, if you're very still, you can see a few small lights drifting toward the ridge.",
        "They don't burn anymore. They just keep it company.",
        "Lookout Nine, signing off.",
    ]

    func updateEnding(_ p: PadInput) {
        if endingCache.isEmpty { endingCache = buildEndingLines() }
        let idx = modeT / 300
        if idx >= endingCache.count || ((p.startPressed) && modeT > 60) {
            setMode(.credits)
            creditsY = 0
        }
        updateWorldAmbient()
        updateNPCs(frozen: true)
    }
}
