package com.bayanai.app

data class WordAnalysis(val word: String, val role: String, val explanation: String)
data class AnalysisResult(val summary: String, val words: List<WordAnalysis>, val note: String)

/** Offline heuristic starter: uncertain parses are explicitly labeled as preliminary. */
object ArabicAnalyzer {
    fun analyze(input: String): AnalysisResult {
        val clean = input.trim()
        if (clean.isEmpty()) return AnalysisResult("اكتب نصًا عربيًا لبدء التحليل.", emptyList(), "")
        val tokens = clean.split(Regex("\\s+")).filter { it.isNotBlank() }
        val words = tokens.mapIndexed { index, token ->
            val w = token.trim('،', '؛', '.', '؟', '!', ':', '(', ')', '"', '«', '»')
            val role = when {
                w in listOf("في", "من", "إلى", "على", "عن", "ب", "ل", "ك", "حتى", "مع") -> "حرف / أداة"
                w in listOf("إن", "أن", "كأن", "لكن", "ليت", "لعل") -> "حرف ناسخ محتمل"
                w in listOf("كان", "أصبح", "صار", "ليس", "بات", "ظل") -> "فعل ناسخ محتمل"
                w.endsWith("ون") || w.endsWith("ين") -> "صيغة جمع محتملة"
                w.startsWith("ال") -> "اسم مُعرّف محتمل"
                index == 0 -> "بداية تركيب"
                else -> "تحتاج إلى سياق"
            }
            val explanation = when {
                role == "حرف / أداة" -> "أداة يتحدد أثرها بحسب نوعها وما يليها."
                role.startsWith("حرف ناسخ") -> "قد تنصب المبتدأ وترفع الخبر؛ يلزم فحص السياق."
                role.startsWith("فعل ناسخ") -> "قد يرفع الاسم وينصب الخبر؛ يلزم فحص السياق."
                role.startsWith("صيغة جمع") -> "النهاية قرينة صرفية محتملة وليست حكمًا قاطعًا."
                role.startsWith("اسم مُعرّف") -> "الـ قرينة تعريف، ولا تحدد وحدها الموقع الإعرابي."
                else -> "لا يمكن الجزم بالموقع الإعرابي من الكلمة منفردة."
            }
            WordAnalysis(token, role, explanation)
        }
        return AnalysisResult(
            "تم تقسيم النص إلى وحدات أولية.",
            words,
            "تحليل محلي أولي وليس إعرابًا نهائيًا؛ الوظائف تتغير بحسب السياق والتشكيل."
        )
    }
}