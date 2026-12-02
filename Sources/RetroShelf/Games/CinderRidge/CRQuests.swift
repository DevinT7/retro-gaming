import Foundation

/// Side quests, your friendship with Hal, and how the ending reflects what you did.
extension CinderRidge {
    static let jonahSpot = CRWorldGen.mineTile(37, 4)
    static let locketSpot = V2(512, 1048)

    var bondLevel: Int { ex.bond >= 8 ? 2 : (ex.bond >= 3 ? 1 : 0) }

    func sideQuestTick() {
        // Nothing per-frame yet beyond what objects and talks handle.
    }

    /// Side quests for the menu, with whether each is done.
    var sideQuests: [(String, Bool)] {
        var qs: [(String, Bool)] = []
        if flag("biscuitQuest") { qs.append(("Find Theo's dog, Biscuit", flag("biscuitHome"))) }
        if flag("lureQuest") { qs.append(("Recover Abe's lucky lure", flag("lureHome"))) }
        if flag("hikerQuest") { qs.append(("Find the missing hiker", flag("jonahSaved"))) }
        if flag("locketQuest") { qs.append(("Return Priya's locket", flag("locketHome"))) }
        if flag("grampsQuest") { qs.append(("Catch Old Gramps", flag("grampsHome"))) }
        if flag("metSilas") && pages.contains(5) { qs.append(("Talk sense into Silas", flag("silasConvinced"))) }
        qs.append(("Elena's pages (\(pages.count)/6)", pages.count == 6))
        qs.append(("Photo album (\(ex.photos.count)/\(CinderRidge.photoSubjects.count))", ex.photos.count == CinderRidge.photoSubjects.count))
        qs.append(("Fish log (\(ex.fishLog.count)/\(CinderRidge.fishKinds.count))", ex.fishLog.count == CinderRidge.fishKinds.count))
        qs.append(("Satellites named (\(ex.sats.count)/\(CinderRidge.satellites.count))", ex.sats.count == CinderRidge.satellites.count))
        return qs
    }

    // MARK: Talks that come before the original ones (return true if handled)

    func talkAbeExtra() -> Bool {
        if !has("rod") {
            give("rod")
            sfx(CRSound.fanfare)
            say([
                ln("abe", "You've got the look of somebody who's never held a fishing rod. No offense."),
                ln("abe", "Here. My spare. Bamboo, older than you. Stand by the water, face it, and give it a cast."),
                ln("", "You got Abe's Old Rod! Face the water and press \(btn(.a)) to fish. Marge buys whatever you catch."),
            ])
            return true
        }
        if flag("grampsCaught") && !flag("grampsHome") {
            set("grampsHome")
            say([
                ln("abe", "Is that... Lord have mercy. That's Gramps. That's my hook in his lip from 1951."),
                ln("abe", "Forty years I've been after that fish. You know what? Let him go. Somebody should get to be old around here."),
                ln("", "You let Old Gramps slip back into Mirror Lake. Abe watches him go with his hat over his heart."),
                ln("abe", "Here. Took this off the bait jar. Don't argue.", { [self] in addMoney(100, "from Abe") }),
            ]) { [self] in save() }
            return true
        }
        if ex.fishCaught >= 3 && !flag("grampsQuest") {
            set("grampsQuest")
            say([
                ln("abe", "You're catching fish now. Real ones. So I'll tell you about Gramps."),
                ln("abe", "Biggest trout in Mirror Lake. Took my first rod clean out of my hands in '51. Still got my hook in his lip."),
                ln("abe", "He only comes up at dawn, or when it's raining. And he likes bait. Good bait. Not that stuff Marge sells. Well. That stuff Marge sells."),
            ])
            return true
        }
        return false
    }

    func talkMargeExtra() -> Bool {
        if flag("gotSupplies") && !has("camera") {
            give("camera"); addCount("film", 12)
            sfx(CRSound.fanfare)
            say([
                ln("marge", "Oh! Almost forgot. The Forest Service sent this for your survey photos. A real camera! Well. A disposable one."),
                ln("", "You got a Camera with 12 shots of film. Equip it in your item slot and press \(btn(.x)) to take a photo."),
                ln("marge", "Diaz pays for good wildlife pictures, I hear. And I sell film, I'll have you know."),
            ])
            return true
        }
        if flag("gotSupplies") && day >= 2 && !flag("locketQuest") {
            set("locketQuest")
            refreshObjects()
            say([
                ln("marge", "Letter came for you, hon. From those campers who left in such a hurry."),
                ln("", "\"Dear Ranger, it's Priya. When we ran from the lake I lost my grandmother's locket. I think it fell somewhere near our campsite. If you find it, could you mail it to me? Marge has my address. Thank you for saving us. -P\""),
                ln("marge", "Poor thing. Have a look around the lake for her, would you?"),
            ])
            return true
        }
        if flag("locketFound") && !flag("locketHome") {
            set("locketHome")
            say([
                ln("marge", "You found it! Oh, look at her grandma. Same smile as Priya."),
                ln("marge", "I'll mail it out today. And she left money for a reward. Insisted on it.", { [self] in addMoney(30, "Priya's reward") }),
            ]) { [self] in save() }
            return true
        }
        guard flag("gotSupplies") || day == 1 else { return false }
        say([ask("marge", "What can I do you for, hon?", [
            ("Let's see what you've got.", [ln("marge", "Take your time.", { [self] in openShop() })]),
            ("Just saying hi.", []),
        ])]) { [self] in if activity == nil { talkMarge() } }
        return true
    }

    func talkDiazExtra() -> Bool {
        let newPhotos = ex.photos.count - ex.photoPaid
        if newPhotos > 0 && flag("metDiaz") {
            ex.photoPaid = ex.photos.count
            say([ln("diaz", "These your survey photos? \(newPhotos == 1 ? "Good shot." : "\(newPhotos) new ones. Good work.") Five dollars apiece, as promised.", { [self] in addMoney(newPhotos * 5, "for survey photos") })])
            return true
        }
        if flag("jonahSaved") && !flag("hikerPaid") {
            set("hikerPaid")
            say([
                ln("diaz", "Jonah Reyes walked into my station this morning with a bandaged ankle and a story about an iron monster. Said a lookout saved him."),
                ln("diaz", "I don't know what's going on in this forest anymore, Wren. But I know who to call."),
                ln("diaz", "Search-and-rescue bounty. You earned it.", { [self] in addMoney(50, "Rescue bounty"); ex.bond += 1 }),
            ]) { [self] in save() }
            return true
        }
        if day >= 3 && flag("metDiaz") && !flag("hikerQuest") {
            set("hikerQuest")
            say([
                ln("diaz", "Wren. I've got a hiker two days overdue. Jonah Reyes. His car's still at the trailhead."),
                ln("diaz", "Last anyone saw him, he was asking about the Old Cinder Mine. It's up the east bluffs, northeast of your tower. Been boarded up for decades."),
                ask("wren", "", [
                    ("I'll find him.", [ln("diaz", "Take a light. That mine runs deep, and it's not safe.")]),
                    ("Why would anyone go in there?", [ln("diaz", "Old-timers say there's still iron down there. Some folks never stop chasing an old story.")]),
                ]),
            ]) { [self] in save() }
            return true
        }
        return false
    }

    func talkSilasExtra() -> Bool {
        guard !flag("fire"), flag("metSilas"), pages.contains(5), !flag("silasConvinced") else { return false }
        say([
            ln("silas", "Ranger. Back again? The drill's warming up, if you came to watch."),
            ask("wren", "", [
                ("Read this. Elena wrote it.", [
                    ln("", "You hand Silas Elena's journal page: \"Every time the drill runs, the old tree's light flickers and more ashlings come.\""),
                    ln("silas", "...Every time. That's... that's exactly when they show up. I thought I was going crazy."),
                    ln("silas", "I'm shutting it down. Today. My boss can fire me from the parking lot.", { [self] in set("silasConvinced"); ex.bond += 1 }),
                    ln("silas", "If there's anything I can do... I've got road flares. Lots of them. Probably shouldn't use them near trees, huh."),
                ]),
                ("Never mind.", [ln("silas", "Suit yourself.")]),
            ]),
        ]) { [self] in save() }
        return true
    }

    func talkJonah() {
        if flag("jonahSaved") {
            say([ln("jonah", ["I'm never going in a mine again. I'm going to take up something safe. Like knitting.", "My ankle's healing. Diaz says I owe you a steak dinner."][(t / 300) % 2])])
            return
        }
        say([
            ln("jonah", "Oh thank God. A person. A real person. I've been down here three days."),
            ln("jonah", "I was looking for old ore samples, and that... thing. It came out of the slag heap. I hid in here and my ankle gave out."),
            ask("wren", "", [
                ("Let's get you out of here.", [ln("jonah", "Yes. Please. Lean on you? Thanks.")]),
                ("Diaz sent me.", [ln("jonah", "The ranger? Bless him. Let's go, before anything else wakes up.")]),
            ]),
        ]) { [self] in
            fade = Fade(dur: 120, action: { [self] in
                set("jonahSaved")
                enterMap("world", x: CinderRidge.mineDoorX, y: CRLayout.cliffY(CinderRidge.mineDoorX) + CRLayout.faceH + 24, dir: 0)
                showToast("You help Jonah all the way out. Tell Diaz the good news.")
                save()
            })
        }
    }

    // MARK: Grove and ending variations

    func groveSceneConvinced() -> [Line] {
        [
            ln("silas", "Ranger! I shut the drill down, I swear, but it was already too late, the whole grove just lit up..."),
            ln("elena", "You stopped drilling? ...Thank you. That buys us a chance."),
            ln("", "The ground splits open in a spray of embers. A stag of charred bark with antlers of living flame unfolds from the ash."),
            ln("silas", "I've got flares! I'll pull it away from you!"),
            ln("", "Silas's flares draw the Warden's attention. It's already weakened before the fight begins."),
            ln("elena", "Wren! When it charges into something, it's stunned. That's your chance!"),
        ]
    }

    func halBondLines() -> [Line] {
        switch bondLevel {
        case 2:
            return [
                ln("hal", "I, uh. I made you something. Don't laugh."),
                ln("", "Hal hands you a hand-drawn map of the night sky, with every satellite you've named labeled in his blocky handwriting."),
                ln("hal", "Dinner at Four on Sundays. Non-negotiable. Elena's cooking. Mostly so I don't."),
            ]
        case 1:
            return [ln("hal", "You know, for a stranger on the radio... you're alright, Nine. You're alright.")]
        default:
            return [ln("hal", "You didn't call much this summer. That's okay. Not everybody's a talker. But the radio's always on, if you want it.")]
        }
    }

    /// The closing narration, shaped by what you did this summer.
    func buildEndingLines() -> [String] {
        var lines = ["Summer ended in October, the way it always does up there: slowly, then all at once.",
                     "The Heartwood kept its leaves until the first snow."]
        lines.append(flag("silasConvinced") ? "Silas came back in the spring with a crew of volunteers and replanted half the Scorch himself."
                                            : "Ridgeline's trucks never came back. Nobody missed them.")
        if flag("jonahSaved") { lines.append("Jonah Reyes sent a postcard from Phoenix. It just said: THANK YOU, LOOKOUT NINE.") }
        if flag("grampsHome") { lines.append("Old Gramps is still out there in Mirror Lake. Abe says hello to him every morning.") }
        lines.append("Elena came down from the ridge. Hal brought pie. It was rhubarb. Nobody made a face.")
        if bondLevel == 2 { lines.append("Hal still calls every night at nine. Neither of you has ever missed one.") }
        if flag("allSats") { lines.append("And every satellite over Cinder Ridge has a name now.") }
        lines.append("Some nights, if you're very still, you can see a few small lights drifting toward the ridge.")
        lines.append("They don't burn anymore. They just keep it company.")
        lines.append("Lookout Nine, signing off.")
        return lines
    }
}
