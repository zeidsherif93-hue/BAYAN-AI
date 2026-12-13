package com.bayanai.app

data class WordAnalysis(val word: String, val role: String, val explanation: String)
data class AnalysisResult(val summary: String, val words: List<WordAnalysis>, val note: String)

/** Conservative offline Arabic inspection; not a full grammatical parser. */
object ArabicAnalyzer {
    private val particles = setOf("في", "من", "إلى", "على", "عن", "ب", "ل", "ك", "حتى", "مع")
    private val nasikhParticles = setOf("إن", "أن", "كأن", "لكن", "ليت", "لعل")
    private val nasikhVerbs = setOf("كان", "أصبح", "صار", "ليس", "بات", "ظل", "أمسى", "أضحى")
    private val commonPastVerbs = setOf("ذهب", "كتب", "قرأ", "درس", "فهم", "قال", "جاء", "عاد", "نجح", "عمل", "خلق")
    private val pronouns = setOf("أنا", "نحن", "أنت", "أنتِ", "أنتم", "أنتن", "هو", "هي", "هما", "هم", "هن")

    fun analyze(input: String): AnalysisResult {
        val clean = input.trim()
        if (clean.isEmpty()) return AnalysisResult("اكتب نصًا عربيًا لبدء التحليل.", emptyList(), "")
        val tokens = clean.split(Regex("\\s+")).filter { it.isNotBlank() }
        val normalized = tokens.map { stripPunctuation(it) }
        val words = tokens.mapIndexed { index, token ->
            val word = normalized[index]
            val previous = normalized.getOrNull(index - 1).orEmpty()
            val role = when {
                word.isBlank() -> "علامة ترقيم"
                word in particles -> "حرف جر / أداة"
                word in nasikhParticles -> "حرف ناسخ محتمل"
                word in nasikhVerbs -> "فعل ناسخ محتمل"
                word in pronouns -> "ضمير منفصل"
                word in commonPastVerbs -> "فعل ماضٍ محتمل"
                previous in nasikhParticles -> "اسم بعد حرف ناسخ — يحتاج ضبطًا"
                previous in nasikhVerbs -> "اسم بعد فعل ناسخ — يحتاج ضبطًا"
                word.endsWith("ون") || word.endsWith("ين") -> "صيغة جمع محتملة"
                word.startsWith("ال") -> "اسم مُعرّف محتمل"
                index == 0 -> "بداية تركيب"
                else -> "تحتاج إلى سياق"
            }
            val explanation = when {
                word.isBlank() -> "علامة ترقيم تفصل أجزاء النص."
                word in particles -> "أداة يتحدد أثرها بحسب نوعها وما يليها؛ حروف الجر تجر الاسم بعدها."
                word in nasikhParticles -> "من أخوات إنّ؛ تنصب الاسم وترفع الخبر عند عملها، مع مراعاة السياق."
                word in nasikhVerbs -> "من الأفعال الناسخة المحتملة؛ ترفع الاسم وتنصب الخبر عند عملها."
                word in pronouns -> "ضمير منفصل، ويتحدد موقعه الإعرابي من علاقته ببقية الجملة."
                word in commonPastVerbs -> "قد يكون فعلًا ماضيًا، لكن يلزم فحص الضمائر والسياق والتشكيل."
                previous in nasikhParticles -> "قد يكون اسم الحرف الناسخ إذا اتصل به في التركيب؛ لا يمكن الجزم دون تحليل الجملة."
                previous in nasikhVerbs -> "قد يكون اسم الفعل الناسخ إذا كان التركيب من هذا الباب؛ يلزم فحص السياق."
                role.startsWith("صيغة جمع") -> "النهاية قرينة صرفية محتملة وليست حكمًا قاطعًا."
                role.startsWith("اسم مُعرّف") -> "الـ قرينة تعريف، ولا تحدد وحدها الموقع الإعرابي."
                else -> "لا يمكن الجزم بالموقع الإعرابي من الكلمة منفردة."
            }
            WordAnalysis(token, role, explanation)
        }
        val arabicCount = normalized.count { it.any { ch -> ch in '\u0621'..'\u064A' } }
        val summary = "تم فحص ${tokens.size} وحدة نصية، منها $arabicCount وحدة تحتوي على حروف عربية."
        return AnalysisResult(
            summary,
            words,
            "تحليل محلي إرشادي قائم على قرائن محدودة، وليس إعرابًا آليًا نهائيًا. قد تتعدد أوجه الإعراب بحسب السياق والتشكيل."
        )
    }

    private fun stripPunctuation(value: String): String =
        value.trim('،', '؛', '.', '؟', '!', ':', '(', ')', '"', '«', '»', '[', ']', 'ـ')
}
