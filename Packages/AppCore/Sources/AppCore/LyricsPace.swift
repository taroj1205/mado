import Foundation

enum LyricsPace {
    struct Beat: Equatable {
        let length: Double
        let morae: Double
    }

    private static let japaneseStart: Unicode.Scalar = "\u{3040}"
    private static let hiragana: ClosedRange<Unicode.Scalar> = "ぁ"..."ゖ"
    private static let katakana: ClosedRange<Unicode.Scalar> = "ァ"..."ヺ"
    private static let prolonged: Unicode.Scalar = "ー"
    private static let smallKana = Set("ぁぃぅぇぉゃゅょゎァィゥェォャュョヮ".unicodeScalars)
    private static let vowels = Set("aeiouyAEIOUY".unicodeScalars)

    static func morae(in text: String) -> Int {
        morae(of: beats(of: text))
    }

    static func morae(of beats: [Beat]) -> Int {
        Int(beats.reduce(0) { $0 + $1.morae }.rounded())
    }

    static func length(of text: some StringProtocol) -> Double {
        Double(text.utf16.count)
    }

    static func beats(of text: String) -> [Beat] {
        var result: [Beat] = []
        var cursor = text.startIndex
        for word in words(in: text) {
            result += text[cursor..<word.range.lowerBound].map { beat($0, morae: 0) }
            result += beats(ofWord: text[word.range], reading: word.reading)
            cursor = word.range.upperBound
        }
        result += text[cursor...].map { beat($0, morae: 0) }
        return result
    }

    private static func words(in text: String) -> [(range: Range<String.Index>, reading: String?)] {
        let length = text.utf16.count
        guard
            let tokenizer = CFStringTokenizerCreate(
                nil, text as CFString, CFRangeMake(0, length),
                kCFStringTokenizerUnitWord, Locale(identifier: "ja") as CFLocale)
        else { return [] }
        var found: [(range: Range<String.Index>, reading: String?)] = []
        while CFStringTokenizerAdvanceToNextToken(tokenizer).rawValue != 0 {
            let span = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let start = String.Index(utf16Offset: span.location, in: text)
            let end = String.Index(utf16Offset: span.location + span.length, in: text)
            guard start >= (found.last?.range.upperBound ?? text.startIndex) else { continue }
            found.append((start..<end, reading(of: text[start..<end], from: tokenizer)))
        }
        return found
    }

    private static func reading(of word: Substring, from tokenizer: CFStringTokenizer) -> String? {
        guard word.unicodeScalars.contains(where: { $0 >= japaneseStart }),
            let latin = CFStringTokenizerCopyCurrentTokenAttribute(
                tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? String
        else { return nil }
        return latin.applyingTransform(.latinToHiragana, reverse: false)
    }

    private static func beats(ofWord word: Substring, reading: String?) -> [Beat] {
        let letters = Array(word)
        guard let reading else {
            let each = Double(count(word)) / Double(max(letters.filter(isLetter).count, 1))
            return letters.map { beat($0, morae: isLetter($0) ? each : 0) }
        }
        let own = letters.map { count(String($0)) }
        let others = letters.filter { !isKana($0) }.count
        let spare = max(Double(count(reading) - own.reduce(0, +)), Double(others))
        return zip(letters, own).map { letter, kana in
            beat(letter, morae: isKana(letter) ? Double(kana) : spare / Double(others))
        }
    }

    private static func beat(_ letter: Character, morae: Double) -> Beat {
        Beat(length: Double(letter.utf16.count), morae: morae)
    }

    private static func isKana(_ letter: Character) -> Bool {
        letter.unicodeScalars.allSatisfy { scalar in
            hiragana.contains(scalar) || katakana.contains(scalar) || scalar == prolonged
        }
    }

    private static func isLetter(_ letter: Character) -> Bool {
        letter.isLetter || letter.isNumber
    }

    private static func count(_ text: some StringProtocol) -> Int {
        var total = 0
        var inVowels = false
        for scalar in text.unicodeScalars {
            if hiragana.contains(scalar) || katakana.contains(scalar) || scalar == prolonged {
                if !smallKana.contains(scalar) { total += 1 }
                inVowels = false
            } else if vowels.contains(scalar) {
                if !inVowels { total += 1 }
                inVowels = true
            } else {
                inVowels = false
            }
        }
        return total
    }
}
