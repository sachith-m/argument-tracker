// HelloViews.swift
// Technical Requirement 1 ("Hello world") and Technical Requirement 2 ("Hello styles").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct HelloWorldView: View {
    var body: some View {
        Text("Hello World")
            .font(.inter(48, .bold))
            .foregroundStyle(Brand.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white.ignoresSafeArea())
            .navigationTitle("Hello World")
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct HelloStylesView: View {
    private let swatches: [(String, String, Color)] = [
        ("Affirmative side", "#2563EB", Brand.affirmative),
        ("Negative side", "#DC2626", Brand.negative),
        ("Dropped-argument alert", "#F59E0B", Brand.dropped),
        ("Neutral text", "#1F2937", Brand.ink),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(text: "Style guide")
                    Text("Hello styles").font(.display(34)).foregroundStyle(Brand.ink)
                }

                Panel {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "Colors")
                        HStack(spacing: 14) {
                            ForEach(swatches, id: \.1) { swatch in
                                VStack(alignment: .leading, spacing: 8) {
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(swatch.2)
                                        .frame(height: 96)
                                    Text(swatch.0).font(.inter(13, .semibold)).foregroundStyle(Brand.ink)
                                    Text(swatch.1).font(.inter(12)).foregroundStyle(Brand.muted).monospaced()
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            SectionLabel(text: "Typeface · Inter")
                            Spacer()
                            if !InterWeight.allCases.allSatisfy(FontRegistry.isInterAvailable) {
                                Label("Inter failed to load", systemImage: "exclamationmark.triangle")
                                    .font(.caption).foregroundStyle(Brand.negative)
                            }
                        }
                        ForEach(InterWeight.allCases) { weight in
                            HStack(alignment: .firstTextBaseline, spacing: 18) {
                                Text("Inter \(weight.label)")
                                    .font(.inter(12, .semibold))
                                    .foregroundStyle(Brand.muted)
                                    .frame(width: 120, alignment: .leading)
                                Text("NUQ: Inflation is already falling without a jobs guarantee.")
                                    .font(.inter(20, weight))
                                    .foregroundStyle(Brand.ink)
                            }
                        }
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "Core icons")
                        HStack(spacing: 14) {
                            ForEach(BrandIcon.allCases) { icon in
                                VStack(spacing: 10) {
                                    BrandIconView(icon: icon, size: 32)
                                        .foregroundStyle(Brand.ink)
                                        .frame(width: 64, height: 64)
                                        .background(RoundedRectangle(cornerRadius: 14).fill(Brand.chip))
                                    Text(icon.label).font(.inter(13, .semibold)).foregroundStyle(Brand.ink)
                                    Text(icon.meaning).font(.inter(11)).foregroundStyle(Brand.muted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "Argument cards")
                        HStack(alignment: .top, spacing: 14) {
                            sampleCard(code: "PC2", title: "A jobs guarantee is an automatic stabilizer", color: Brand.affirmative, dropped: false)
                            sampleCard(code: "CC1", title: "A $15 public wage floor causes inflation", color: Brand.negative, dropped: false)
                            sampleCard(code: "PC4", title: "~11 million people move above the poverty line", color: Brand.affirmative, dropped: true)
                        }
                    }
                }
            }
            .padding(32)
        }
        .background(Brand.paper.ignoresSafeArea())
        .navigationTitle("Style guide")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sampleCard(code: String, title: String, color: Color, dropped: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(code).font(.inter(13, .bold))
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(color)
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.inter(15, .semibold)).foregroundStyle(Brand.ink)
                if dropped {
                    HStack(spacing: 3) {
                        BrandIconView(icon: .alertTriangle, size: 11)
                        Text("Dropped")
                    }
                    .font(.inter(11, .bold))
                    .foregroundStyle(Color(hex: 0x78350F))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Brand.dropped))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(IndexCardLines())
        }
        .background(dropped ? Color(hex: 0xFFF7E0) : .white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(dropped ? Brand.dropped : color.opacity(0.45), lineWidth: dropped ? 3 : 1.5))
        .shadow(color: dropped ? Brand.dropped.opacity(0.5) : .black.opacity(0.08), radius: dropped ? 8 : 4)
    }
}
