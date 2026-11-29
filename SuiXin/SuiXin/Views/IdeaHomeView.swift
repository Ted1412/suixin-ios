import SwiftData
import SwiftUI

struct IdeaHomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Idea.createdAt, order: .reverse) private var ideas: [Idea]
    @State private var draft = ""
    @State private var search = ""
    @State private var isSearching = false
    @FocusState private var searchFocused: Bool

    private var visibleIdeas: [Idea] {
        let keyword = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return keyword.isEmpty ? ideas : ideas.filter { $0.body.localizedStandardContains(keyword) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    IdeaComposer(draft: $draft, placeholder: "此刻在想什么？") {
                        try Idea.save(draft, in: context)
                        draft = ""
                    }

                    Text(isSearching ? "搜索记录" : "最近记录")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)

                    if isSearching {
                        searchField
                    }

                    if visibleIdeas.isEmpty {
                        Text(search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "还没有记录" : "没有找到相关记录")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(visibleIdeas) { idea in
                        NavigationLink {
                            IdeaDetailView(idea: idea)
                        } label: {
                            IdeaRow(idea: idea)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("idea-row")
                    }
                }
                .frame(maxWidth: 640)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("随心")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isSearching.toggle()
                        if !isSearching { search = "" }
                    } label: {
                        Label(isSearching ? "关闭搜索" : "搜索", systemImage: isSearching ? "xmark" : "magnifyingglass")
                            .labelStyle(.iconOnly)
                    }
                    .tint(.primary)
                    .accessibilityIdentifier("toggle-search")
                }
            }
        }
    }

    private var searchField: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("搜索正文", text: $search)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
                .accessibilityIdentifier("idea-search")
            if !search.isEmpty {
                Button { search = "" } label: {
                    Label("清空关键词", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .task { searchFocused = true }
    }
}

private struct IdeaRow: View {
    let idea: Idea

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(idea.body)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text(idea.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(15)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

private struct IdeaDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String
    let idea: Idea

    init(idea: Idea) {
        self.idea = idea
        _draft = State(initialValue: idea.body)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(idea.createdAt.formatted(date: .long, time: .shortened))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                IdeaComposer(draft: $draft, placeholder: "继续写下你的想法", canSave: draft != idea.body, minimumHeight: 220) {
                    try Idea.save(draft, editing: idea, in: context)
                    dismiss()
                }
            }
            .frame(maxWidth: 640)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("记录")
        .navigationBarTitleDisplayMode(.inline)
    }
}
