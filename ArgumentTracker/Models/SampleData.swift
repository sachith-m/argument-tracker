// SampleData.swift
// A realistic, fully flowed Public Forum round plus sample research briefs, so staff can explore
// every feature without setting anything up. All names and evidence below are demo content.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation

enum SampleData {
    static let resolution = "Resolved: The United States federal government should implement a federal jobs guarantee."

    static func demoRound() -> Round {
        var round = Round(title: "Quarterfinal · Room 214", format: .publicForum, resolution: resolution)
        round.tournament = "Penn Invitational (demo)"
        round.teamOne = "Central HS AB"
        round.teamTwo = "Lakeside MR"
        round.judge = "Maya Chen"
        round.groups = [
            .init(name: "Economy", hex: ColorGroup.palette[0]),
            .init(name: "Poverty", hex: ColorGroup.palette[1]),
            .init(name: "Inflation", hex: ColorGroup.palette[2]),
            .init(name: "Framework", hex: ColorGroup.palette[3]),
            .init(name: "Implementation", hex: ColorGroup.palette[4]),
            .init(name: "Evidence", hex: ColorGroup.palette[5]),
        ]

        let speeches = round.speeches
        func speechID(_ abbr: String) -> UUID { speeches.first { $0.abbr == abbr }!.id }

        var order: [UUID: Double] = [:]
        func card(_ abbr: String, _ title: String, _ details: String = "", tags: [String] = [], group: Int? = nil,
                  their: String = "", mine: String = "", keywords: String = "") -> UUID {
            let sid = speechID(abbr)
            let position = order[sid, default: 0]
            order[sid] = position + 1
            var c = ArgumentCard(speechID: sid, order: position, title: title, details: details, tags: tags, groupIndex: group)
            c.theirText = their
            c.myText = mine
            c.keywords = keywords
            round.cards.append(c)
            return c.id
        }
        func link(_ from: UUID, _ to: UUID, _ kind: CardLink.Kind = .responds) {
            round.links.append(CardLink(fromID: from, toID: to, kind: kind))
        }

        // Pro Constructive
        let pc1 = card("PC", "Framework: weigh by people lifted out of poverty",
                       "Prefer impacts to the worst-off; poverty is the clearest measure of welfare.",
                       tags: ["FW"], group: 3)
        let pc2 = card("PC", "C1: A jobs guarantee is an automatic stabilizer",
                       "Program grows in recessions and shrinks in booms, so demand stays up when private hiring falls.",
                       tags: ["EV"], group: 0,
                       their: "Says recessions end faster when public payrolls expand automatically.",
                       keywords: "recession stabilizer unemployment demand")
        let pc3 = card("PC", "C2: Ends long-term unemployment scarring",
                       "Long spells of unemployment cut lifetime earnings; a guaranteed job keeps skills and work history.",
                       tags: ["EV"], group: 1, keywords: "long-term unemployment scarring earnings")
        let pc4 = card("PC", "Impact: ~11 million people move above the poverty line",
                       "Full-time work at a $15 floor plus benefits clears the poverty line for most households.",
                       tags: ["IMP"], group: 1)

        // Con Constructive
        let cc1 = card("CC", "C1: A $15 public wage floor causes inflation",
                       "Private employers must match the public wage, pushing up prices across low-wage sectors.",
                       tags: ["EV"], group: 2, keywords: "inflation wage floor prices")
        let cc2 = card("CC", "C2: Crowds out private-sector hiring",
                       "Workers leave small businesses for guaranteed public jobs; firms cannot compete on benefits.",
                       group: 0, keywords: "private sector hiring small business crowding out")
        let cc3 = card("CC", "C3: Implementation is impossible at national scale",
                       "Needs millions of placements with supervisors and real work; agencies lack capacity.",
                       tags: ["AN"], group: 4)

        // Pro Rebuttal
        let pr1 = card("PR", "Inflation is non-unique: prices are already cooling without a JG",
                       tags: ["NUQ"], group: 2)
        let pr2 = card("PR", "Turn: the JG anchors prices like a buffer stock",
                       "Public wage is fixed, so it sets a price anchor instead of chasing private wages up.",
                       tags: ["T/L", "EV"], group: 2, keywords: "buffer stock price anchor inflation")
        let pr3 = card("PR", "Crowd-out only happens at full employment, when the program shrinks",
                       group: 0)

        // Con Rebuttal
        let cr1 = card("CR", "No link: takes ~18 months to scale up, too slow to stabilize",
                       "A recession is over before the program can place people.",
                       tags: ["NL"], group: 0, keywords: "scale up delay recession")
        let cr2 = card("CR", "Scarring is solved by existing job-training programs",
                       tags: ["NUQ"], group: 1, keywords: "job training programs")
        let cr3 = card("CR", "Prefer long-term growth over short-term poverty metrics",
                       tags: ["FW"], group: 3)

        // Pro Summary
        let ps1 = card("PS", "Pilot programs placed workers within weeks",
                       "Municipal pilot hired long-term unemployed residents in its first month.",
                       tags: ["EV"], group: 0, keywords: "pilot program long-term unemployed")
        let ps2 = card("PS", "Growth means nothing if the gains skip the poor",
                       tags: ["WGH"], group: 3)
        let ps3 = card("PS", "Implementation: AmeriCorps and state workforce boards already exist",
                       tags: ["NEW"], group: 4)
        let ps4 = card("PS", "Extend the buffer-stock turn", tags: ["EXT"], group: 2)

        // Con Summary
        let cs1 = card("CS", "Buffer-stock theory is untested at national scale",
                       tags: ["AN"], group: 2)
        let cs2 = card("CS", "The pilot was one small town; it doesn't scale",
                       group: 0)
        let cs3 = card("CS", "Extend crowd-out: Pro only answered it at full employment",
                       tags: ["EXT"], group: 0)

        // Pro Final Focus
        let pff1 = card("PFF", "Stabilizer prevents the next recession's poverty spike",
                        tags: ["WGH"], group: 0)
        let pff2 = card("PFF", "Con never answered the 11 million out of poverty",
                        tags: ["EXT", "IMP"], group: 1)
        let pff3 = card("PFF", "Turn stands: Con never contested non-uniqueness",
                        group: 2)

        // Con Final Focus
        let cff1 = card("CFF", "Inflation hits the poorest first, so it outweighs on Pro's own framework",
                        tags: ["WGH"], group: 2)
        let cff2 = card("CFF", "Pilot can't scale, so the stabilizer claim collapses",
                        group: 0)
        let cff3 = card("CFF", "Pro's implementation answer was new in summary",
                        tags: ["NEW"], group: 4)

        // Threads
        link(pr1, cc1); link(pr2, cc1); link(pr3, cc2)
        link(cr1, pc2); link(cr2, pc3); link(cr3, pc1)
        link(ps1, cr1); link(ps2, cr3); link(ps3, cc3); link(ps4, pr2, .extends)
        link(cs1, pr2); link(cs2, ps1); link(cs3, pr3)
        link(pff1, cs2); link(pff2, pc4, .extends); link(pff3, cs1)
        link(cff1, pff3); link(cff2, pff1); link(cff3, ps3)

        // The round has finished, so every unanswered argument shows as dropped.
        round.progressIndex = round.segments.count
        // Lay the cards out on the free-form map, one band per clash.
        round.autoLayout()
        round.judgeNotes = "Close round. Pro's stabilizer story is cleaner, but Con's inflation weighing in FF is the best Con argument. Check whether the poverty impact was ever answered."
        round.speechNotes[speechID("CR").uuidString] = "Con skipped the 11M poverty impact entirely."
        round.speechNotes[speechID("PS").uuidString] = "AmeriCorps answer is new. Don't evaluate it heavily."
        return round
    }

    static func researchDocuments() -> [ResearchDocument] {
        [
            ResearchDocument(
                title: "Job guarantees as automatic stabilizers",
                source: "Sample economics brief (demo data)",
                tag: "Evidence",
                text: """
                An employment guarantee works as an automatic stabilizer. When a recession begins and private employers cut payrolls, displaced workers can move into public-service jobs at a fixed wage. Program spending rises automatically during the downturn and falls during the recovery, without waiting for Congress to pass a stimulus bill.

                Because enrollment expands exactly when private demand collapses, household income and consumer demand are supported during the recession. Economists who favor the proposal argue that this countercyclical design shortens recessions and reduces the number of people who become long-term unemployed.

                Critics respond that the speed of scale-up is the weak point. Building administrative capacity, approving projects, and hiring supervisors can take many months, which means the stabilizer may arrive after a short recession is already over.

                A buffer-stock design keeps the public wage fixed. Supporters say a fixed wage acts as a price anchor: the program hires at that wage when labor is cheap and loses workers to the private sector when wages rise, which they argue limits inflation instead of causing it.
                """,
                isSample: true
            ),
            ResearchDocument(
                title: "Inflation risks of a public wage floor",
                source: "Sample policy memo (demo data)",
                tag: "Evidence",
                text: """
                A national public wage floor of fifteen dollars an hour would reset the minimum that private employers must pay to keep low-wage workers. Restaurants, retail, and care work would face the largest wage pressure, and some of those costs would be passed on as higher prices.

                Inflation from higher labor costs is likely to be concentrated in sectors where low-income households spend most of their budget, such as food and childcare. For those households, even modest inflation can offset part of the wage gain.

                The size of the effect depends on the state of the economy. When unemployment is high, a wage floor mostly employs idle workers and has little effect on prices. When unemployment is already low, the program competes directly with private hiring and inflation risk is greater.

                Small businesses report the most concern about crowding out. A guaranteed public job with health benefits could draw workers away from small firms that cannot match the benefits package, reducing private-sector hiring in rural areas.
                """,
                isSample: true
            ),
            ResearchDocument(
                title: "Long-term unemployment and scarring",
                source: "Sample labor research summary (demo data)",
                tag: "Background",
                text: """
                Workers who stay unemployed for more than six months face lasting scarring effects. Their lifetime earnings fall, their skills depreciate, and employers screen them out because of the gap in their work history.

                Existing job-training programs reach only a small share of the long-term unemployed, and completion rates are low when trainees have no income during the program. Paid work experience tends to improve later employment more than classroom training alone.

                Poverty rates among households with a long-term unemployed adult are several times higher than average. Guaranteed paid work would move many of these households above the poverty line, especially when paired with health benefits and childcare support.
                """,
                isSample: true
            ),
            ResearchDocument(
                title: "Municipal job guarantee pilot: first-year notes",
                source: "Sample case study (demo data)",
                tag: "Case",
                text: """
                A small municipal pilot offered every long-term unemployed resident a paid job or training placement. The pilot placed its first participants within weeks by partnering with local nonprofits, parks, and elder-care services.

                Participants reported better wellbeing and stronger social connection. Researchers caution that a town of a few thousand people is very different from a national program, and that administrative capacity at national scale remains the central implementation question.

                Program administrators relied on existing workforce boards and service organizations to supervise placements, which they argue is a model that national implementation could copy through AmeriCorps-style networks.
                """,
                isSample: true
            ),
        ]
    }
}
