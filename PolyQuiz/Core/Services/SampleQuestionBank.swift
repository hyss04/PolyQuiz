//
//  SampleQuestionBank.swift
//  PolyQuiz
//
//  Placeholder questions: 6 per category (2 per difficulty).
//  Replace with Firestore / AI-generated questions later.
//

import Foundation

enum SampleQuestionBank {
    private static func make(
        _ category: QuizCategory,
        _ difficulty: QuestionDifficulty,
        _ prompt: String,
        _ options: [String],
        answer: Int,
        explanation: String
    ) -> QuizQuestion {
        QuizQuestion(
            prompt: prompt,
            options: options,
            correctIndex: answer,
            difficulty: difficulty,
            explanation: explanation,
            category: category
        )
    }

    static let all: [QuizQuestion] = [
        // MARK: Reasoning
        make(.reasoning, .easy, "What comes next: 2, 4, 6, 8, ?",
             ["9", "10", "12", "11"], answer: 1,
             explanation: "The sequence adds 2 each time, so after 8 comes 10."),
        make(.reasoning, .easy, "Which one does not belong: Apple, Banana, Carrot, Mango?",
             ["Apple", "Banana", "Carrot", "Mango"], answer: 2,
             explanation: "Carrot is a vegetable; the others are fruits."),
        make(.reasoning, .medium, "What comes next: 1, 1, 2, 3, 5, ?",
             ["6", "7", "8", "9"], answer: 2,
             explanation: "Each number is the sum of the two before it (3 + 5 = 8)."),
        make(.reasoning, .medium, "All Bloops are Razzies, and all Razzies are Lazzies. Are all Bloops Lazzies?",
             ["Yes", "No", "Only some", "Cannot tell"], answer: 0,
             explanation: "Bloops fit inside Razzies, and Razzies fit inside Lazzies, so every Bloop is a Lazzie."),
        make(.reasoning, .hard, "What comes next: 2, 6, 12, 20, 30, ?",
             ["38", "40", "42", "44"], answer: 2,
             explanation: "The gaps grow by 2 each time: +4, +6, +8, +10, so the next gap is +12 and 30 + 12 = 42."),
        make(.reasoning, .hard, "A bat and a ball cost 1.10 in total. The bat costs 1.00 more than the ball. How much is the ball?",
             ["0.10", "0.05", "0.15", "0.01"], answer: 1,
             explanation: "If the ball is x, the bat is x + 1.00, so 2x + 1.00 = 1.10 and x = 0.05."),

        // MARK: Memory
        make(.memory, .easy, "How many sides does a hexagon have?",
             ["5", "6", "7", "8"], answer: 1,
             explanation: "Hexa- means six, so a hexagon has six sides."),
        make(.memory, .easy, "Which colour do you get by mixing blue and yellow?",
             ["Green", "Purple", "Orange", "Brown"], answer: 0,
             explanation: "Blue and yellow are primary colours that combine to make green."),
        make(.memory, .medium, "What is the chemical symbol for sodium?",
             ["So", "Sd", "Na", "S"], answer: 2,
             explanation: "Na comes from the Latin name natrium."),
        make(.memory, .medium, "How many months of the year have 31 days?",
             ["5", "6", "7", "8"], answer: 2,
             explanation: "January, March, May, July, August, October and December have 31 days."),
        make(.memory, .hard, "In which year was the first iPhone released?",
             ["2005", "2007", "2008", "2010"], answer: 1,
             explanation: "Apple released the first iPhone in June 2007."),
        make(.memory, .hard, "How many bones does an adult human body have?",
             ["186", "206", "226", "256"], answer: 1,
             explanation: "Babies have more, but many fuse as we grow, leaving 206 in adults."),

        // MARK: Language
        make(.language, .easy, "Which word is a synonym of \"happy\"?",
             ["Joyful", "Gloomy", "Angry", "Tired"], answer: 0,
             explanation: "Joyful means feeling or showing happiness."),
        make(.language, .easy, "Which spelling is correct?",
             ["Neccessary", "Necessary", "Necesary", "Neccesary"], answer: 1,
             explanation: "Necessary has one c and two s's."),
        make(.language, .medium, "What is the plural of \"criterion\"?",
             ["Criterions", "Criteria", "Criterias", "Criterii"], answer: 1,
             explanation: "Criterion comes from Greek and keeps its Greek plural, criteria."),
        make(.language, .medium, "Which sentence is correct?",
             ["Their going to the park.", "There going to the park.", "They're going to the park.", "Theyre going to the park."], answer: 2,
             explanation: "They're is short for \"they are\"."),
        make(.language, .hard, "What does \"ubiquitous\" mean?",
             ["Rare", "Present everywhere", "Very old", "Easily broken"], answer: 1,
             explanation: "Ubiquitous describes something that seems to be found everywhere."),
        make(.language, .hard, "Which word means \"to make less severe\"?",
             ["Exacerbate", "Mitigate", "Aggravate", "Escalate"], answer: 1,
             explanation: "To mitigate is to reduce how serious or harmful something is. The other three make things worse."),

        // MARK: General Knowledge
        make(.generalKnowledge, .easy, "What is the capital of France?",
             ["Lyon", "Marseille", "Paris", "Nice"], answer: 2,
             explanation: "Paris is the capital and largest city of France."),
        make(.generalKnowledge, .easy, "Which is the largest ocean on Earth?",
             ["Atlantic", "Indian", "Arctic", "Pacific"], answer: 3,
             explanation: "The Pacific Ocean covers about a third of the planet's surface."),
        make(.generalKnowledge, .medium, "Who painted the Mona Lisa?",
             ["Michelangelo", "Leonardo da Vinci", "Raphael", "Donatello"], answer: 1,
             explanation: "Leonardo da Vinci painted the Mona Lisa in the early 1500s."),
        make(.generalKnowledge, .medium, "Which is the longest river in Africa?",
             ["Congo", "Niger", "Nile", "Zambezi"], answer: 2,
             explanation: "The Nile is the longest river in Africa and one of the longest in the world."),
        make(.generalKnowledge, .hard, "In which year did the Berlin Wall fall?",
             ["1987", "1989", "1991", "1993"], answer: 1,
             explanation: "The Berlin Wall fell on 9 November 1989."),
        make(.generalKnowledge, .hard, "Who wrote \"Don Quixote\"?",
             ["Miguel de Cervantes", "Lope de Vega", "Gabriel García Márquez", "Federico García Lorca"], answer: 0,
             explanation: "Miguel de Cervantes published Don Quixote in two parts, in 1605 and 1615."),

        // MARK: Bahrain
        make(.bahrain, .easy, "What is the capital of Bahrain?",
             ["Manama", "Muharraq", "Riffa", "Isa Town"], answer: 0,
             explanation: "Manama is Bahrain's capital and largest city. Muharraq, Riffa and Isa Town are other well-known cities and towns, but they are not the capital."),
        make(.bahrain, .easy, "Bahrain is an island nation in which body of water?",
             ["Red Sea", "Arabian Gulf", "Mediterranean Sea", "Caspian Sea"], answer: 1,
             explanation: "Bahrain is an archipelago in the Arabian Gulf."),
        make(.bahrain, .medium, "What is the currency of Bahrain?",
             ["Bahraini Dinar", "Bahraini Riyal", "Bahraini Dirham", "Bahraini Rupee"], answer: 0,
             explanation: "The Bahraini Dinar (BHD) is the national currency."),
        make(.bahrain, .medium, "Which ancient civilisation is Bahrain associated with?",
             ["Dilmun", "Sumer", "Babylon", "Phoenicia"], answer: 0,
             explanation: "Dilmun was a Bronze Age trading civilisation centred on Bahrain."),
        make(.bahrain, .hard, "The UNESCO-listed Pearling Path in Muharraq is linked to which industry?",
             ["Pearl diving", "Date farming", "Oil drilling", "Boat building"], answer: 0,
             explanation: "The Pearling Path preserves buildings and sites from Bahrain's pearl-diving economy."),
        make(.bahrain, .hard, "Where is Bahrain's Formula 1 circuit located?",
             ["Sakhir", "Manama", "Riffa", "Hamad Town"], answer: 0,
             explanation: "The Bahrain International Circuit is in Sakhir."),

        // MARK: Science
        make(.science, .easy, "Which planet is known as the Red Planet?",
             ["Venus", "Mars", "Jupiter", "Mercury"], answer: 1,
             explanation: "Iron oxide on its surface gives Mars its red colour."),
        make(.science, .easy, "Which gas do plants absorb from the air for photosynthesis?",
             ["Oxygen", "Nitrogen", "Carbon dioxide", "Hydrogen"], answer: 2,
             explanation: "Plants take in carbon dioxide and release oxygen."),
        make(.science, .medium, "Which part of the cell is called its powerhouse?",
             ["Nucleus", "Ribosome", "Mitochondria", "Golgi apparatus"], answer: 2,
             explanation: "Mitochondria produce most of the cell's energy."),
        make(.science, .medium, "Which force keeps the planets in orbit around the Sun?",
             ["Magnetism", "Gravity", "Friction", "Inertia"], answer: 1,
             explanation: "The Sun's gravity pulls the planets and keeps them in orbit."),
        make(.science, .hard, "Roughly how fast does light travel in a vacuum?",
             ["300,000 km/s", "150,000 km/s", "30,000 km/s", "3,000,000 km/s"], answer: 0,
             explanation: "Light travels at about 299,792 km/s, which rounds to 300,000 km/s."),
        make(.science, .hard, "Which gas makes up most of Earth's atmosphere?",
             ["Oxygen", "Nitrogen", "Argon", "Carbon dioxide"], answer: 1,
             explanation: "Nitrogen is about 78% of the atmosphere; oxygen is about 21%.")
    ]
}
