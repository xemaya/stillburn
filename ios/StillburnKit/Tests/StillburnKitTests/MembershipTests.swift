import Testing
import Foundation
@testable import StillburnKit

@MainActor @Suite struct MembershipTests {
    @Test func accessFollowsTheStore() async {
        let store = SampleSubscriptions(subscribed: false)
        let membership = Membership(store: store)
        #expect(membership.access == .unknown)
        await membership.check()
        #expect(membership.access == .closed)
        store.subscribed = true
        await membership.check()
        #expect(membership.access == .open)
    }

    @Test func yearlyIsOfferedFirst() async {
        let membership = Membership(store: SampleSubscriptions())
        await membership.loadPlans()
        #expect(membership.plans.map(\.term) == [.year, .week])
        #expect(!membership.plansFailed)
    }

    @Test func anUnreachableStoreIsSaidSo() async {
        let store = SampleSubscriptions()
        store.unreachable = true
        let membership = Membership(store: store)
        await membership.loadPlans()
        #expect(membership.plans.isEmpty)
        #expect(membership.plansFailed)
    }

    @Test func onlyACompletedPurchaseOpensTheBook() async throws {
        let store = SampleSubscriptions()
        let membership = Membership(store: store)
        await membership.check()
        await membership.loadPlans()
        let yearly = try #require(membership.plans.first)

        store.outcome = .cancelled
        #expect(try await membership.buy(yearly) == .cancelled)
        #expect(membership.access == .closed)

        store.outcome = .pending
        #expect(try await membership.buy(yearly) == .pending)
        #expect(membership.access == .closed)

        store.outcome = .subscribed
        #expect(try await membership.buy(yearly) == .subscribed)
        #expect(membership.access == .open)
    }

    @Test func restoreOpensOnlyWhatWasBought() async throws {
        let store = SampleSubscriptions(subscribed: false)
        let membership = Membership(store: store)
        #expect(try await !membership.restore())
        #expect(membership.access == .closed)
        store.subscribed = true
        #expect(try await membership.restore())
        #expect(membership.access == .open)
    }

    @Test func theTermsSayWhatWillBeCharged() {
        let trial = Plan(id: Plan.yearlyID, term: .year, price: "$49.99", trialDays: 3)
        #expect(trial.action == "Begin 3-day trial")
        #expect(trial.terms == "3 days free, then $49.99 a year. Renews until you cancel.")

        let noTrial = Plan(id: Plan.yearlyID, term: .year, price: "$49.99")
        #expect(noTrial.action == "Subscribe")
        #expect(noTrial.terms == "$49.99 a year, starting today. Renews until you cancel.")

        let weekly = Plan(id: Plan.weeklyID, term: .week, price: "€7,99")
        #expect(weekly.terms == "€7,99 a week, starting today. Renews until you cancel.")
    }

    @Test func theConfigurationSellsWhatTheAppAsksFor() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Stillburn/Stillburn.storekit")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let groups = try #require(json["subscriptionGroups"] as? [[String: Any]])
        let subscriptions = groups.flatMap { $0["subscriptions"] as? [[String: Any]] ?? [] }
        let byID = Dictionary(uniqueKeysWithValues: subscriptions.map { ($0["productID"] as? String ?? "", $0) })
        #expect(Set(byID.keys) == AppStoreSubscriptions.productIDs)
        #expect(byID[Plan.yearlyID]?["recurringSubscriptionPeriod"] as? String == "P1Y")
        #expect(byID[Plan.yearlyID]?["displayPrice"] as? String == "49.99")
        let intro = byID[Plan.yearlyID]?["introductoryOffer"] as? [String: Any]
        #expect(intro?["paymentMode"] as? String == "free")
        #expect(intro?["subscriptionPeriod"] as? String == "P3D")
        #expect(byID[Plan.weeklyID]?["recurringSubscriptionPeriod"] as? String == "P1W")
        #expect(byID[Plan.weeklyID]?["displayPrice"] as? String == "6.99")
    }
}
