package com.bayanai.app

data class WordAnalysis(val word: String, val role: String, val explanation: String)
data class AnalysisResult(
    val summary: String,
    val words: List<WordAnalysis>,
    val note: String,
    val structureHint: String = ""
)

/**
 * Conservative offline Arabic analyzer.
 *
 * This is a teaching aid based on surface clues, not a complete parser.
 * Every context-dependent conclusion is deliberately marked as possible.
 */
object ArabicAnalyzer {
    private val particles = setOf(
        "في", "من", "الى", "على", "عن", "حتى", "مع", "منذ", "مذ", "رب",
        "بين", "دون", "خلال", "حول", "لدى", "عند", "تحت", "فوق", "قبل", "بعد"
    )
    private val nasikhParticles = setOf("ان", "أن", "إن", "لكن", "لكنّ", "كأن", "ليت", "لعل")
    private val nasikhVerbs = setOf("كان", "أصبح", "اصبح", "صار", "ليس", "بات", "ظل", "أمسى", "امسى", "أضحى", "اضحى")
    private val commonPastVerbs = setOf(
        "ذهب", "كتب", "قرأ", "قرا", "درس", "فهم", "قال", "جاء", "عاد", "نجح",
        "عمل", "خلق", "جلس", "خرج", "دخل", "شرب", "أكل", "اكل", "فتح", "حفظ",
        "سمع", "رأى", "راى", "بدأ", "بدا", "سافر", "لعب", "سأل", "سال"
    )
    private val pronouns = setOf(
        "أنا", "انا", "نحن", "أنت", "انت", "أنتِ", "انتي", "أنتم", "انتم",
        "أنتن", "انتن", "هو", "هي", "هما", "هم", "هن"
    )
    private val punctuation = setOf(
        '،', '؛', '.', '؟', '!', ':', '：', ',', '?', ';', '(', ')', '[', ']',
        '{', '}', '"', '\'', '«', '»', '“', '”', 'ـ'
    )

    fun analyze(input: String): AnalysisResult {
        val clean = input.trim()
        if (clean.isEmpty()) {
            return AnalysisResult("اكتب نصًا عربيًا لبدء التحليل.", emptyList(), "", "")
        }

        val tokens = clean.split(Regex("\\s+")).filter { it.isNotBlank() }
        val normalized = tokens.map { normalizeForLookup(stripPunctuation(it)) }
        val roles = normalized.mapIndexed { index, word ->
            classify(word, normalized.getOrNull(index - 1).orEmpty(), normalized.getOrNull(index - 2).orEmpty())
        }
        val words = tokens.mapIndexed { index, token ->
            val word = normalized[index]
            val classification = roles[index]
            WordAnalysis(token, classification.first, classification.second)
        }

        val arabicCount = normalized.count { token -> token.any { it in '\u0621'..'\u064A' } }
        val structureHint = inferStructure(normalized, roles)
        val summary = "تم فحص ${tokens.size} وحدة نصية، منها $arabicCount وحدة تحتوي على حروف عربية."
        val note = buildString {
            append("قراءة تركيبية أولية: ").append(structureHint).append("\n")
            append("هذا تحليل محلي إرشادي يعتمد على قرائن لغوية محدودة، وليس إعرابًا آليًا نهائيًا. ")
            append("قد تتعدد أوجه الإعراب بحسب السياق والتشكيل، ويجب مراجعة النتيجة في النص الكامل.")
        }
        return AnalysisResult(summary, words, note, structureHint)
    }

    private fun classify(word: String, previous: String, beforePrevious: String): Pair<String, String> {
        if (word.isBlank()) return "علامة ترقيم" to "علامة ترقيم أو رمز مستقل."
        if (word in particles) return "حرف جر" to "يجر الاسم بعده في الاستعمال المعتاد، ويُحدَّد متعلق الجار والمجرور من السياق."
        if (word in nasikhParticles) return "حرف ناسخ محتمل" to "من الحروف الناسخة؛ ينصب الاسم ويرفع الخبر عند عمله."
        if (word in nasikhVerbs) return "فعل ناسخ محتمل" to "من الأفعال الناسخة؛ يرفع الاسم وينصب الخبر عند عمله."
        if (word in pronouns) return "ضمير منفصل" to "ضمير منفصل، ويتحدد محله الإعرابي بحسب موقعه في الجملة."
        if (previous in nasikhParticles) return "اسم حرف ناسخ محتمل" to "قد يكون اسم الحرف الناسخ، ويحتاج تعيينه إلى ضبط الجملة وخبر الحرف."
        if (previous in nasikhVerbs) return "اسم فعل ناسخ محتمل" to "قد يكون اسم الفعل الناسخ، ويحتاج تعيينه إلى فحص التركيب كاملًا."
        if (previous in particles) return "اسم مجرور محتمل" to "وقوعه بعد حرف جر قرينة على الجر، لكن يلزم فحص نوع الكلمة والتركيب."
        if (word in commonPastVerbs) return "فعل ماضٍ محتمل" to "يطابق فعلًا ماضيًا شائعًا؛ قد تتغير القراءة بحسب الضبط والسياق."
        if (looksLikePresentVerb(word)) return "فعل مضارع محتمل" to "تبدأ الكلمة بحرف من أحرف المضارعة؛ هذه قرينة أولية وليست حكمًا قاطعًا."
        if (beforePrevious in commonPastVerbs || looksLikePresentVerb(beforePrevious)) {
            return "فاعل محتمل" to "قد تكون الكلمة فاعلًا للفعل السابق، لكن يلزم فحص المطابقة والتركيب."
        }
        if (word.endsWith("ون") || word.endsWith("ين") || word.endsWith("ات")) {
            return "صيغة جمع محتملة" to "نهاية الكلمة قد تشير إلى جمع؛ لا تكفي وحدها لتحديد النوع أو الإعراب."
        }
        if (word.startsWith("ال") && word.length > 2) {
            return "اسم مُعرّف محتمل" to "وجود (الـ) قرينة على التعريف، ولا يحدد وحده الموقع الإعرابي."
        }
        if (word.length > 1 && word.any { it in '\u0621'..'\u064A' }) {
            return "كلمة عربية — تحتاج سياقًا" to "لا يمكن تحديد نوعها أو موقعها الإعرابي بثقة من الكلمة منفردة."
        }
        return "رمز أو كلمة غير عربية" to "لم تُصنّف هذه الوحدة ضمن القواعد العربية الأولية المتاحة."
    }

    private fun looksLikePresentVerb(word: String): Boolean {
        if (word.length < 3) return false
        val startsWithImperfectPrefix = word.first() in setOf('أ', 'ا', 'ن', 'ي', 'ت')
        return startsWithImperfectPrefix && word.any { it in '\u0621'..'\u064A' }
    }

    private fun inferStructure(words: List<String>, roles: List<Pair<String, String>>): String {
        val first = words.firstOrNull().orEmpty()
        val firstRole = roles.firstOrNull()?.first.orEmpty()
        return when {
            firstRole.startsWith("فعل ماضٍ") || firstRole.startsWith("فعل مضارع") ->
                "بداية النص بفعل؛ قد يكون تركيبًا فعليًا."
            firstRole == "ضمير منفصل" || firstRole == "اسم مُعرّف محتمل" ->
                "بداية النص بضمير أو اسم معرّف؛ قد يكون تركيبًا اسميًا."
            first in nasikhParticles || first in particles ->
                "يبدأ النص بأداة؛ يلزم تحديد الجملة التي تتعلق بها."
            else -> "لم تتوفر قرائن كافية لتحديد نوع التركيب بثقة."
        }
    }

    private fun stripPunctuation(value: String): String =
        value.trim().trim { it in punctuation }

    private fun normalizeForLookup(value: String): String {
        val withoutMarks = buildString {
            value.forEach { ch ->
                val isArabicMark = ch in '\u064B'..'\u065F' || ch == '\u0670' || ch in '\u06D6'..'\u06ED'
                if (!isArabicMark && ch != '\u0640') append(ch)
            }
        }
        return withoutMarks
            .replace('أ', 'ا')
            .replace('إ', 'ا')
            .replace('آ', 'ا')
            .replace('ى', 'ي')
    }
}
