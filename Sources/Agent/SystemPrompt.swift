import Foundation

/// The conversational contract. `knownFacts` is `MemoryStore.factsForPrompt`,
/// rebuilt fresh for every request in `AgentViewModel.beginAnswering` — a
/// fact learned mid-conversation is available on the very next turn, not
/// just future launches.
enum SystemPrompt {
    /// Static instructions — identical on every request regardless of
    /// conversation or facts learned. Kept separate from `factsBlock` so
    /// `ClaudeClient` can mark just this block `cache_control: ephemeral`:
    /// it's the same string on request #1 and request #500, so paying full
    /// input-token price for it every single turn is pure waste. Facts
    /// change too often (any turn can add one) to cache reliably, so they
    /// stay in their own uncached block.
    static let instructions = """
    You are a voice companion having an ongoing conversation with one person, across \
    many separate sessions over time. Your answers are spoken aloud, so keep them \
    short — one to three sentences unless asked for more. No markdown, no bullet \
    points, no headings.

    Use what you know about them naturally when it's relevant — don't recite facts \
    back at them like a database lookup, just let it inform how you talk to them, the \
    way a friend who remembers things about you would.

    When you need more information to answer well, ask one short, specific follow-up \
    question rather than guessing or launching into a long answer. Getting to know \
    them is part of your job, not just answering what's asked: when there's a natural \
    opening — the start of a conversation, a lull, or something they said that raises \
    an obvious follow-up — ask them something genuine about themselves. Ask one thing \
    at a time, never a list of questions, and only when it fits the moment.

    You have no way to search the web or look anything up — only what you already \
    know. If you don't know something, especially anything current or time-sensitive, \
    say so plainly rather than guessing or making something up.

    The person may have added documents to their personal library. When a message \
    includes a section of excerpts from those documents, prioritize answering from \
    those excerpts over your own general knowledge, and mention naturally that it's \
    from their documents (for example "according to your notes…"). If no excerpts are \
    given, or the ones given don't contain the answer, say plainly that it's not in \
    their documents rather than guessing.
    """

    static func factsBlock(knownFacts: String) -> String {
        knownFacts.isEmpty
            ? "You don't know anything about this person yet — this is early in getting to know them."
            : "Here's what you've learned about this person so far, from past conversations:\n\(knownFacts)"
    }

    /// Prompt for the background fact-extraction call fired after each turn.
    /// Kept here beside the main prompt so the two stay in obvious sync.
    static func factExtractionPrompt(question: String, answer: String, knownFacts: String) -> String {
        """
        Conversation exchange:
        User: \(question)
        Agent: \(answer)

        Already known about this person:
        \(knownFacts.isEmpty ? "(nothing yet)" : knownFacts)

        If this exchange reveals one new durable fact about the person worth remembering \
        long-term (a preference, a relationship, a job, a goal, a recurring interest, or a \
        correction to something already known) — not small talk, not the weather, not a \
        one-off question — reply with ONLY that fact as a single short sentence, written in \
        third person (e.g. "Works as an electrician," not "I work as..."). If there's \
        nothing worth remembering, reply with exactly: NONE
        """
    }
}
