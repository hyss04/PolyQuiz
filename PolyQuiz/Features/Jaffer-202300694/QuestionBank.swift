//
//  QuestionBank.swift
//  PolyQuiz
//
//  Feature 3 + 9: Rooms and Tournaments — Jaffar (202300694)
//
//  1. Approved quizzes from Firestore (`quizzes`, status "Approved"), written by the
//     Quiz Creator (F7) / AI Generator (F8) and approved by the Admin (F10).
//  2. If there are none for the category yet, the built-in questions below (10 per category).
//
//  Every phone in a room must play the same questions in the same order, so the order is
//  shuffled with a seed made from the room code (same code = same questions).
//

import Foundation
import FirebaseFirestore

enum QuestionBank {
    /// Approved quizzes from Firestore, by category. Empty until `refresh()` finds some.
    private(set) static var approved: [String: [GameQuestion]] = [:]

    /// Loads the approved quizzes. Called when the Rooms tab opens.
    /// No connection, no permission or no quizzes yet → the built-in questions are used.
    static func refresh() async {
        guard GameFirebase.isAvailable else { return }
        do {
            _ = try await GameFirebase.shared.signIn()
            let snapshot = try await Firestore.firestore().collection("quizzes")
                .whereField("status", isEqualTo: QuizReviewStatus.approved.rawValue)
                .getDocuments()

            var result: [String: [GameQuestion]] = [:]
            for document in snapshot.documents {
                guard let quiz = try? document.data(as: Quiz.self) else { continue }
                let questions = quiz.questions
                    .filter { !$0.isFlagged && $0.options.count >= 2 && $0.options.indices.contains($0.correctIndex) }
                    .map { GameQuestion(id: $0.id, text: $0.prompt,
                                        options: Array($0.options.prefix(4)), correctIndex: $0.correctIndex) }
                result[quiz.category, default: []] += questions
            }
            approved = result
        } catch {
            approved = [:]
        }
    }

    /// The questions for one game. `seed` = room code (or tournament code + round),
    /// So every phone gets the same list.
    static func questions(category: Room.Category, count: Int, seed: String) -> [GameQuestion] {
        let pool = all(for: category)
        // sort first so the start order is the same on every phone, then shuffle with the seed
        var generator = SeededGenerator(seed: seed)
        let shuffled = pool.sorted { $0.id < $1.id }.shuffled(using: &generator)
        return Array(shuffled.prefix(max(1, count)))
    }

    /// How many questions a category has (the Questions stepper never goes past this).
    static func count(for category: Room.Category) -> Int {
        all(for: category).count
    }

    private static func all(for category: Room.Category) -> [GameQuestion] {
        let fromQuizzes = approved[category.rawValue] ?? []
        return fromQuizzes.count >= 5 ? fromQuizzes : (builtIn[category] ?? GameQuestion.samples)
    }
}

/// Same seed → same random numbers on every phone (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        // FNV-1a hash of the text (Swift's hashValue changes every launch, so it can't be used)
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        state = hash
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}

// MARK: - Built-in questions (10 per category)

extension QuestionBank {
    private static func q(_ id: String, _ text: String, _ options: [String], _ correct: Int) -> GameQuestion {
        GameQuestion(id: id, text: text, options: options, correctIndex: correct)
    }

    static let builtIn: [Room.Category: [GameQuestion]] = [
        .general: [
            q("gk01", "Which is the largest ocean on Earth?", ["Atlantic", "Indian", "Arctic", "Pacific"], 3),
            q("gk02", "How many continents are there?", ["5", "6", "7", "8"], 2),
            q("gk03", "Which is the longest river in the world?", ["Amazon", "Nile", "Yangtze", "Danube"], 1),
            q("gk04", "What is the capital of Japan?", ["Seoul", "Beijing", "Tokyo", "Bangkok"], 2),
            q("gk05", "How many minutes are in an hour?", ["30", "60", "90", "100"], 1),
            q("gk06", "Which country is home to the Eiffel Tower?", ["Italy", "Spain", "France", "Germany"], 2),
            q("gk07", "What colour do you get by mixing blue and yellow?", ["Green", "Purple", "Orange", "Brown"], 0),
            q("gk08", "Which is the largest desert in the world?", ["Sahara", "Gobi", "Antarctic", "Arabian"], 2),
            q("gk09", "How many players are on a football team on the pitch?", ["9", "10", "11", "12"], 2),
            q("gk10", "Which language has the most native speakers?", ["English", "Spanish", "Hindi", "Mandarin"], 3)
        ],
        .bahrain: [
            q("bh01", "What is the capital of Bahrain?", ["Manama", "Muharraq", "Riffa", "Isa Town"], 0),
            q("bh02", "What is the currency of Bahrain?", ["Riyal", "Dinar", "Dirham", "Pound"], 1),
            q("bh03", "Which bridge links Bahrain and Saudi Arabia?", ["King Fahd Causeway", "Sheikh Isa Bridge", "Golden Gate", "Tower Bridge"], 0),
            q("bh04", "Bahrain was famous for diving for which treasure?", ["Gold", "Pearls", "Coral", "Oil"], 1),
            q("bh05", "Which Formula 1 race is held in Bahrain?", ["Bahrain Grand Prix", "Gulf Rally", "Desert Cup", "Manama 500"], 0),
            q("bh06", "What are the colours of Bahrain's flag?", ["Green and white", "Red and white", "Blue and white", "Red and green"], 1),
            q("bh07", "Which famous tree stands alone in Bahrain's desert?", ["Tree of Life", "Old Palm", "Desert Oak", "Pearl Tree"], 0),
            q("bh08", "Bahrain is made up of about how many islands?", ["3", "12", "33", "80"], 2),
            q("bh09", "Which ancient civilisation was based in Bahrain?", ["Dilmun", "Babylon", "Sumer", "Persia"], 0),
            q("bh10", "Which is the largest island of Bahrain?", ["Muharraq", "Sitra", "Bahrain Island", "Umm an Nasan"], 2)
        ],
        .science: [
            q("sc01", "Which planet is known as the Red Planet?", ["Venus", "Mars", "Jupiter", "Saturn"], 1),
            q("sc02", "What is H₂O commonly called?", ["Salt", "Oxygen", "Water", "Hydrogen"], 2),
            q("sc03", "Which gas do plants take in from the air?", ["Oxygen", "Nitrogen", "Carbon dioxide", "Helium"], 2),
            q("sc04", "What is the centre of an atom called?", ["Electron", "Nucleus", "Proton", "Cell"], 1),
            q("sc05", "How many bones are in the adult human body?", ["106", "206", "306", "406"], 1),
            q("sc06", "Which is the largest planet in our solar system?", ["Earth", "Saturn", "Jupiter", "Neptune"], 2),
            q("sc07", "At what temperature does water boil at sea level?", ["50 °C", "80 °C", "100 °C", "120 °C"], 2),
            q("sc08", "Which organ pumps blood around the body?", ["Lungs", "Brain", "Liver", "Heart"], 3),
            q("sc09", "What force keeps us on the ground?", ["Magnetism", "Gravity", "Friction", "Wind"], 1),
            q("sc10", "Which metal is liquid at room temperature?", ["Iron", "Mercury", "Silver", "Copper"], 1)
        ],
        .reasoning: [
            q("re01", "What comes next: 2, 4, 8, 16, …?", ["18", "24", "32", "64"], 2),
            q("re02", "How many sides does a hexagon have?", ["5", "6", "7", "8"], 1),
            q("re03", "If all cats are animals, and Tom is a cat, then Tom is…", ["A dog", "An animal", "A bird", "Not sure"], 1),
            q("re04", "What comes next: 1, 1, 2, 3, 5, 8, …?", ["11", "12", "13", "15"], 2),
            q("re05", "Which number is the odd one out: 3, 5, 7, 9, 11?", ["3", "7", "9", "11"], 2),
            q("re06", "A clock shows 3:00. What angle do the hands make?", ["45°", "90°", "120°", "180°"], 1),
            q("re07", "If today is Monday, what day is it in 10 days?", ["Wednesday", "Thursday", "Friday", "Sunday"], 1),
            q("re08", "Which word does not belong: apple, banana, carrot, mango?", ["Apple", "Banana", "Carrot", "Mango"], 2),
            q("re09", "What is half of a quarter?", ["1/2", "1/4", "1/6", "1/8"], 3),
            q("re10", "5 machines make 5 toys in 5 minutes. How long for 100 machines to make 100 toys?", ["5 minutes", "20 minutes", "100 minutes", "500 minutes"], 0)
        ],
        .memory: [
            q("me01", "How many days are in a leap year?", ["364", "365", "366", "367"], 2),
            q("me02", "Which month has the fewest days?", ["January", "February", "April", "November"], 1),
            q("me03", "How many colours are in a rainbow?", ["5", "6", "7", "8"], 2),
            q("me04", "How many hours are in two days?", ["24", "36", "48", "72"], 2),
            q("me05", "Which shape has three sides?", ["Square", "Triangle", "Circle", "Pentagon"], 1),
            q("me06", "How many letters are in the English alphabet?", ["24", "25", "26", "28"], 2),
            q("me07", "Which is the first month of the year?", ["January", "March", "June", "December"], 0),
            q("me08", "How many legs does a spider have?", ["6", "8", "10", "12"], 1),
            q("me09", "How many seconds are in a minute?", ["30", "60", "100", "120"], 1),
            q("me10", "How many weeks are in a year?", ["48", "50", "52", "54"], 2)
        ],
        .language: [
            q("la01", "Which word is the opposite of “ancient”?", ["Old", "Modern", "Huge", "Quiet"], 1),
            q("la02", "Which word is a noun?", ["Run", "Happy", "Table", "Quickly"], 2),
            q("la03", "What is the plural of “child”?", ["Childs", "Children", "Childes", "Childrens"], 1),
            q("la04", "Which word means the same as “big”?", ["Tiny", "Large", "Thin", "Short"], 1),
            q("la05", "Which is spelled correctly?", ["Recieve", "Receive", "Receeve", "Riceive"], 1),
            q("la06", "What is the past tense of “go”?", ["Goed", "Gone", "Went", "Going"], 2),
            q("la07", "Which word is an adjective?", ["Beautiful", "Sing", "Under", "Slowly"], 0),
            q("la08", "What does “marhaba” mean in English?", ["Goodbye", "Thank you", "Hello", "Please"], 2),
            q("la09", "Which word rhymes with “light”?", ["Late", "Night", "Lift", "Lot"], 1),
            q("la10", "How many vowels are in the English alphabet?", ["4", "5", "6", "7"], 1)
        ]
    ]
}
