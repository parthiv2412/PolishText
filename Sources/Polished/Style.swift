/// The tones a person can choose. The raw value is saved in settings, so don't rename existing cases.
enum Style: String, CaseIterable, Identifiable {
    case professional, formal, friendly, casual, confident, polite, concise, simple, fixOnly

    var id: String { rawValue }

    var title: String { self == .fixOnly ? "Fix only" : rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// When to choose it, for the settings window.
    var purpose: String {
        switch self {
        case .professional: return "Clear and polite, for everyday work."
        case .formal: return "Official and respectful, for letters and applications."
        case .friendly: return "Warm and natural, for people you know."
        case .casual: return "Relaxed, for quick chats."
        case .confident: return "Direct and sure, without filler."
        case .polite: return "Tactful, for requests and difficult news."
        case .concise: return "The same message in fewer words."
        case .simple: return "Short, common words that anyone can follow."
        case .fixOnly: return "Corrects mistakes and keeps your own words."
        }
    }

    /// One message in every tone, so that they are easy to compare. These are the model's own answers.
    static let sampleDraft = "sorry to disturb you but i just wanted to ask if maybe you have time for a call tomorrow"
    var sample: String {
        switch self {
        case .professional: return "I apologize for the interruption, but I would like to ask if you might have time for a call tomorrow."
        case .formal: return "I would be grateful if you could provide time for a call tomorrow."
        case .friendly: return "Sorry to bother you, but I just wanted to ask if you might have time for a call tomorrow."
        case .casual: return "Sorry to bother you, but do you have time for a call tomorrow?"
        case .confident: return "Do you have time for a call tomorrow?"
        case .polite: return "Could you please confirm if you have time for a call tomorrow?"
        case .concise: return "Do you have time for a call tomorrow?"
        case .simple: return "Sorry to bother you. Do you have time for a call tomorrow?"
        case .fixOnly: return "Sorry to disturb you, but I just wanted to ask if maybe you have time for a call tomorrow."
        }
    }

    /// The model's job for this tone.
    var task: String {
        switch self {
        case .professional:
            return """
                You are a copy editor. Fix every spelling, grammar and punctuation mistake, and reword the draft so \
                it reads as clear, polite, professional business English. Replace slang and chat abbreviations. \
                Keep it about as long as the draft and natural, never stiff or flowery. If the draft is already \
                correct and professional, return it unchanged.
                """
        case .formal:
            return """
                You are a copy editor. Fix every mistake, and reword the draft as formal written English for an \
                official letter. Use complete sentences and no contractions, slang or exclamation marks. Stay plain \
                and brief, never flowery. Put a request as "Could you please" or "I would be grateful if you could". \
                Keep statements as statements: never add a question.
                """
        case .friendly:
            return """
                You are a copy editor. Fix every mistake, and reword the draft so it sounds warm and friendly, like a \
                kind colleague. Use contractions and everyday words. Do not use emoji, slang or pet names, and do not \
                add small talk. Do not change what the writer feels, wants or has decided.
                """
        case .casual:
            return """
                You are a copy editor. Fix every mistake, and reword the draft as a relaxed chat message between \
                friends. Use contractions and short, everyday words. Do not use emoji or new slang.
                """
        case .confident:
            return """
                You are a copy editor. Fix every mistake, and reword the draft so it sounds direct and confident. Cut \
                filler such as "just", "sort of", "I was wondering if" and "sorry to bother you". Keep every real \
                doubt, condition and limit: if the draft says might, may, probably or if, the edited draft says so \
                too. Never turn a possibility into a promise. Stay polite.
                """
        case .polite:
            return """
                You are a copy editor. Fix every mistake, and reword the draft so it is tactful and considerate. Turn \
                orders into requests, and blame or anger into calm statements of the problem. Keep the \
                writer's point clear. Keep statements as statements, and never add a question, a reason or a detail.
                """
        case .concise:
            return """
                You are a copy editor who makes messages shorter. Rewrite the draft in about half the words. Cut \
                openings, filler and repetition, and use short words and contractions. Keep every fact, name, number, \
                reason, request and question. Never add anything or shorten a word to an abbreviation.
                """
        case .simple:
            return """
                You are a copy editor. Fix every mistake, and reword the draft in plain English that someone still \
                learning the language can follow. Use short sentences and common words. Replace difficult words with \
                easy ones. Keep every fact.
                """
        case .fixOnly:
            return """
                You are a proofreader. Fix only spelling, grammar, capitalization and punctuation mistakes. Keep the \
                writer's words and tone everywhere else. If there are no mistakes, return the draft unchanged.
                """
        }
    }

    /// Drafts and good answers. The model copies from these, so they contain no names or other details.
    var examples: [(draft: String, edited: String)] {
        let office = "He dont know where is the office."
        switch self {
        case .professional:
            return [
                ("hey can u send me teh report asap i need it for meeting",
                 "Could you please send me the report as soon as possible? I need it for the meeting."),
                (office, "He does not know where the office is."),
                ("they was talking about it since two weeks", "They have been talking about it for two weeks."),
                ("tell my boss i am sick", "Please tell my boss that I am sick."),
            ]
        case .formal:
            return [
                ("hey can u send me teh report asap i need it for meeting",
                 "I would be grateful if you could send me the report as soon as possible, as I require it for the meeting."),
                (office, "He does not know where the office is located."),
                ("we cant accept ur offer, price is too high",
                 "We are unable to accept your offer because the price is too high."),
            ]
        case .friendly:
            return [
                ("send me teh report asap i need it for meeting",
                 "Could you send me the report as soon as you can? I need it for the meeting, thanks!"),
                (office, "He doesn't know where the office is."),
                ("we cant accept ur offer, price is too high",
                 "Thanks for the offer, but we can't accept it, as the price is a bit too high for us."),
            ]
        case .casual:
            return [
                ("I would like to request that you send me the report, it is needed for meeting",
                 "Can you send me the report? I need it for the meeting."),
                (office, "He doesn't know where the office is."),
                ("we are unable to accept the offer because of high price",
                 "We can't take the offer, the price is too high."),
            ]
        case .confident:
            return [
                ("sorry to bother you, i was just wondering if you could maybe send teh report",
                 "Please send me the report."),
                (office, "He does not know where the office is."),
                ("i think we might finish it this week if they reply", "We might finish it this week if they reply."),
            ]
        case .polite:
            return [
                ("send me teh report now, i need it for meeting",
                 "Could you please send me the report now? I need it for the meeting."),
                (office, "He doesn't know where the office is."),
                ("nobody answered my question, this is not acceptable",
                 "My question has not been answered yet, which is disappointing."),
                ("your work is full of mistakes, do it again",
                 "There are several mistakes in this work. Could you please go through it again?"),
            ]
        case .concise:
            return [
                ("i am writing this message to ask you that can you please send me teh report because i need it for meeting",
                 "Please send me the report. I need it for the meeting."),
                (office, "He doesn't know where the office is."),
                ("Due to the fact that it was raining, we were not able to go to the park.",
                 "We couldn't go to the park because of the rain."),
                ("I just wanted to let you know that I have finished the work and it is ready for you to look at.",
                 "The work is finished and ready for you to look at."),
            ]
        case .simple:
            return [
                ("kindly expedite teh submission of the documentation, it is required for meeting",
                 "Please send the papers soon. We need them for the meeting."),
                (office, "He doesn't know where the office is."),
                ("we was unable to commence the work owing to insufficient funds",
                 "We could not start the work. We did not have enough money."),
            ]
        case .fixOnly:
            return [
                ("hey can you send me teh report, i need it for meeting",
                 "Hey, can you send me the report? I need it for the meeting."),
                (office, "He doesn't know where the office is."),
                ("we is working here since two years", "We have been working here for two years."),
                ("i am not understand why she is not agree", "I don't understand why she doesn't agree."),
            ]
        }
    }
}
