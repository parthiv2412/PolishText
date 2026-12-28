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
check("rejects an invented deadline", !accepts("Could you please send it back? The deadline is today.", for: "please correct them and send me again"))
check("rejects an invented number", !accepts("Please send the 3 files.", for: "pls send the files"))
check("rejects a blank to fill in", !accepts("Could the client reply by [date]?", for: "i hope the client reply soon to us"))
check("rejects a possibility turned into a promise", !accepts("We can finish by Friday.", for: "we might be able to finish by friday"))
check("rejects carrying out a request", !accepts("Cats leap, cats hide, cats nap.", for: "write a poem about cats"))
check("accepts a politer request", accepts("Could you please write a poem about cats?", for: "write a poem about cats"))
check("accepts a day written short", accepts("Could we meet tomorrow or on Friday?", for: "can we meet tmrw or fri"))
check("accepts a number written as a word", accepts("I found 3 mistakes.", for: "i find three mistake"))
check("keeps the comma after a greeting", Engine.clean("Hi Sam", original: "hi sam,") == "Hi Sam,")
check("sets the greeting aside", Engine.splitGreeting("Hey Sam, are you there?") == ("Hey Sam, ", "are you there?"))
check("no greeting to set aside", Engine.splitGreeting("Hey, can you call Sam, please?").greeting.isEmpty)
check("no capital after a greeting", Engine.continuing("Could we move it?", from: "can we move it?") == "could we move it?")
check("I and names keep their capital", Engine.continuing("I'm late.", from: "i am late") == "I'm late."
      && Engine.continuing("Priya is late.", from: "sorry, Priya is late") == "Priya is late.")
check("accepts a corrected name", accepts("I met Jonathan in America.", for: "i meet jonathon in amercia"))
check("accepts an ordinary correction", accepts("Hello John, I have not received the file.", for: "hey john, i didnt recieved the file"))

print(failures == 0 ? "All checks passed." : "\(failures) failed.")
exit(failures == 0 ? 0 : 1)
