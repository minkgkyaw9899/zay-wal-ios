import SwiftUI

/// One member's cost, role and paid-in position since the last reset, from the server.
struct MemberRow: View {
    let member: Member
    let currency: Currency

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            TrailingValueRow {
                MemberIdentity(member: member, nameFont: .headline)
            } trailing: {
                MoneyText(amount: member.monthShare, currency: currency).font(.headline)
            }
            if member.balance < 0 {
                StatusLabel(kind: .over, amount: -member.balance, currency: currency).font(.footnote)
            } else {
                StatusLabel(kind: .within, amount: member.balance, currency: currency).font(.footnote)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
