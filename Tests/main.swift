// Checks for the parts that don't need the language model or another app. Run with scripts/test.sh.
import Foundation

var failures = 0
func check(_ name: String, _ passed: Bool) {
    print(passed ? "PASS" : "FAIL", name)
    if !passed { failures += 1 }
}

// Finding the paragraph to correct
let text = "First one.\n\n  Second 😀 para  \n\n" as NSString
check("caret inside a paragraph", TextAccess.paragraph(in: text, at: 3)?.0 == "First one.")
check("caret on a blank line uses the paragraph before", TextAccess.paragraph(in: text, at: 11)?.0 == "First one.")
let last = TextAccess.paragraph(in: text, at: text.length)
check("spaces are trimmed and emoji kept", last?.0 == "Second 😀 para" && last.map { text.substring(with: $0.1) } == last?.0)
check("empty text", TextAccess.paragraph(in: "", at: 0) == nil)
check("only blank lines", TextAccess.paragraph(in: "\n \n", at: 3) == nil)

// Marking what changed
let diff = WordDiff("i has a apple today", "I have an apple today")
check("both versions stay complete",
      diff.old.map(\.text).joined() == "i has a apple today" && diff.new.map(\.text).joined() == "I have an apple today")
check("only the changed words are marked", diff.new.filter(\.changed).map(\.text) == ["I", "have", "an"])
check("no changes", WordDiff("a b", "a b").count == 0)

// Rejecting unsafe suggestions
func accepts(_ suggestion: String, for original: String) -> Bool { Engine.isFaithful(suggestion, to: original) }
check("rejects an invented name", !accepts("Sara and I were scheduled to discuss the budget.", for: "Me and him was going to discuss the budget"))
check("rejects a lost number", !accepts("The budget is large.", for: "budget is $4,500 big"))
check("rejects a lost link", !accepts("Please see the link here.", for: "see https://example.com/x pls"))
check("rejects a refusal", !accepts("I cannot fulfill this request.", for: "write a poem about cats now"))
check("rejects my turning into your", !accepts("Please tell your boss about it.", for: "write to my boss about it"))
check("accepts a corrected name", accepts("I met Jonathan in America.", for: "i meet jonathon in amercia"))
check("accepts an ordinary correction", accepts("Hello John, I have not received the file.", for: "hey john, i didnt recieved the file"))

print(failures == 0 ? "All checks passed." : "\(failures) failed.")
exit(failures == 0 ? 0 : 1)
