package com.bayanai.app

data class WordAnalysis(val word: String, val role: String, val explanation: String)
data class AnalysisSection(val title: String, val items: List<String>)
data class AnalysisResult(
    val summary: String,
    val words: List<WordAnalysis>,
    val note: String,
    val sections: List<AnalysisSection> = emptyList()
)

/**
 * Offline, rule-based Arabic text inspection.
 * It deliberately labels uncertain parses as احتمالي rather than inventing certainty.
 */
object ArabicAnalyzer {
    private val prepositions = setOf("في", "من", "إلى", "على", "عن", "ب", "ل", "ك", "حتى", "منذ", "رب", "تاء")
    private val nasikhParticles = setOf("إن", "أن", "كأن", "لكن", "ليت", "لعل")
    private val nasikhVerbs = setOf("كان", "أصبح", "صار", "ليس", "بات", "ظل", "أمسى", "أضحى")
    private val pronouns = setOf("أنا", "نحن", "أنت", "أنتِ", "أنتم", "أنتن", "هو", "هي", "هما", "هم", "هن")
    private val conjunctions = setOf("و", "ف", "ثم", "أو", "أم", "بل", "لكن", "لا")
    private val demonstratives = setOf("هذا", "هذه", "هذان", "هاتان", "هؤلاء", "ذلك", "تلك", "أولئك")
    private val commonVerbs = setOf("ذهب", "كتب", "قرأ", "درس", "فهم", "قال", "جاء", "عاد", "نجح", "عمل", "خلق", "رأى", "سمع", "أحب", "يحُب", "يكتب", "يقرأ", "يدرس", "يفهم", "يذهب", "يسعى", "يقول", "يجتهد", "ينجح", "يشرق", "يضيء", "أضاء")
    private val transitiveVerbs = setOf("كتب", "قرأ", "فهم", "رأى", "سمع", "أحب", "خلق", "حفظ", "شرح", "فتح", "أضاء")
    private val glossary = mapOf(
        "العلم" to "المعرفة وإدراك الحقائق، وقد يأتي بمعنى الراية بحسب السياق.",
        "النور" to "الضياء، ويستعمل حقيقةً ومجازًا للهداية والوضوح.",
        "الحق" to "الصواب أو الثابت، ويتحدد المراد بالسياق.",
        "القلب" to "عضو معروف، ويأتي مجازًا لمركز الشعور والإدراك.",
        "الأمل" to "رجاء حصول أمر محبوب.",
        "الحياة" to "العيش، وقد تستعمل للدلالة على النشاط أو المعنى.",
        "الليل" to "الفترة من غروب الشمس إلى طلوع الفجر.",
        "الصبر" to "حبس النفس على ما يشق أو الثبات عند الشدائد.",
        "الحرية" to "الخلاص من القيد، وقد تكون حرية الرأي أو الاختيار."
    )
    private val morphology = mapOf(
        "كاتب" to "الجذر: ك ت ب؛ الوزن: فاعل؛ اسم فاعل من كتب.",
        "مكتوب" to "الجذر: ك ت ب؛ الوزن: مفعول؛ اسم مفعول من كتب.",
        "كتاب" to "الجذر: ك ت ب؛ اسم يدل على المكتوب أو مجموع الصفحات؛ وزنه الصرفي يحتاج ضبطًا بحسب الاشتقاق.",
        "علم" to "الجذر: ع ل م؛ قد يكون مصدرًا أو فعلًا ماضيًا بحسب التشكيل والسياق.",
        "العلم" to "الجذر: ع ل م؛ اسم معرف، وقد يراد به المعرفة أو الراية.",
        "مجتهد" to "الجذر: ج ه د؛ اسم فاعل من اجتهد.",
        "جميل" to "الجذر: ج م ل؛ صفة على وزن فعيل."
    )

    private fun normalize(s: String): String = s
        .replace(Regex("[\\u064B-\\u065F\\u0670\\u0640]"), "")
        .replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
        .replace("ى", "ي")

    private fun bare(s: String): String = normalize(s).trim('،','؛','.', '؟','! ',':','(',')','"','«','»','[',']','{','}','ـ')

    fun analyze(input: String): AnalysisResult {
        val clean = input.trim()
        if (clean.isEmpty()) return AnalysisResult("اكتب نصًا عربيًا لبدء التحليل.", emptyList(), "أدخل جملة أو بيتًا أو فقرة.")
        val tokens = clean.split(Regex("\\s+")).filter { it.isNotBlank() }
        val wordsOnly = tokens.map { bare(it) }
        val sections = mutableListOf<AnalysisSection>()
        val wordResults = tokens.mapIndexed { i, original ->
            val w = wordsOnly[i]
            val p = wordsOnly.getOrNull(i - 1).orEmpty()
            val n = wordsOnly.getOrNull(i + 1).orEmpty()
            val role = when {
                w.isBlank() -> "علامة ترقيم"
                w in prepositions -> "حرف جر"
                w in nasikhParticles -> "حرف ناسخ"
                w in nasikhVerbs -> "فعل ناسخ"
                w in conjunctions -> "حرف عطف / استدراك"
                w in pronouns -> "ضمير منفصل"
                w in demonstratives -> "اسم إشارة"
                w in commonVerbs || w.startsWith("ي") && w.length >= 3 -> "فعل محتمل"
                p in prepositions -> "اسم مجرور محتمل"
                p in nasikhParticles -> "اسم حرف ناسخ محتمل"
                p in nasikhVerbs -> "اسم فعل ناسخ محتمل"
                w.startsWith("ال") -> "اسم مُعرّف محتمل"
                w.endsWith("ون") || w.endsWith("ين") || w.endsWith("ات") -> "صيغة جمع محتملة"
                else -> "اسم / وصف محتمل"
            }
            val why = when (role) {
                "حرف جر" -> "يجر الاسم بعده إذا استُعمل حرف جر أصليًا؛ وقد تتغير الوظيفة في بعض التراكيب."
                "حرف ناسخ" -> "من أخوات إنّ؛ تنصب الاسم وترفع الخبر عند العمل."
                "فعل ناسخ" -> "من أخوات كان؛ ترفع الاسم وتنصب الخبر عند العمل."
                "حرف عطف / استدراك" -> "يربط بين مفردات أو جمل، وتحدد دلالته العلاقة بين الطرفين."
                "ضمير منفصل" -> "ضمير مستقل، وموقعه قد يكون مبتدأ أو توكيدًا أو غير ذلك بحسب التركيب."
                "اسم إشارة" -> "يدل على مشار إليه، ويُعرب بحسب موقعه في الجملة."
                "اسم مجرور محتمل" -> "وقوعه بعد حرف جر قرينة على الجر؛ يلزم التحقق من اتصال العامل به."
                "اسم حرف ناسخ محتمل" -> "قد يكون اسم الحرف الناسخ منصوبًا إذا اتصل به في التركيب."
                "اسم فعل ناسخ محتمل" -> "قد يكون اسم الفعل الناسخ مرفوعًا إذا كان التركيب من هذا الباب."
                "فعل محتمل" -> "قرينة معجمية أو صرفية على الفعل؛ لا يحسم الزمن أو الإعراب دون ضبط وسياق."
                else -> "التصنيف أولي، ولا يكفي شكل الكلمة وحده لتحديد موقعها الإعرابي."
            }
            WordAnalysis(original, role, why)
        }

        val first = wordsOnly.firstOrNull().orEmpty()
        val sentenceType = when {
            first in commonVerbs || first.startsWith("ي") -> "تبدأ الجملة بفعل أو صيغة فعلية؛ قد تكون جملة فعلية."
            first in nasikhParticles -> "تبدأ الجملة بحرف ناسخ؛ يُتوقع اسم منصوب وخبر مرفوع."
            first in nasikhVerbs -> "تبدأ الجملة بفعل ناسخ؛ يُتوقع اسم مرفوع وخبر منصوب."
            clean.contains("؟") -> "تتضمن الجملة أسلوب استفهام."
            clean.contains("!") -> "تتضمن علامة تعجب، وقد تؤدي معنى انفعاليًا."
            else -> "قد تكون جملة اسمية إذا بدأت باسم؛ يلزم فحص الخبر وبقية العلاقات."
        }
        sections += AnalysisSection("نوع الجملة وبناؤها", listOf(sentenceType))
        val syntax = mutableListOf<String>()
        wordsOnly.forEachIndexed { i, w ->
            val prev = wordsOnly.getOrNull(i - 1).orEmpty()
            val next = wordsOnly.getOrNull(i + 1).orEmpty()
            if (prev in prepositions && w.isNotBlank()) syntax += "«${tokens[i]}»: اسم بعد حرف جر؛ علامة الجر غير محسومة من النص غير المشكول."
            if (prev in nasikhParticles && w.isNotBlank()) syntax += "«${tokens[i]}»: مرشح لاسم إنّ وأخواتها، منصوب إذا اكتمل التركيب."
            if (prev in nasikhVerbs && w.isNotBlank()) syntax += "«${tokens[i]}»: مرشح لاسم كان وأخواتها، مرفوع إذا اكتمل التركيب."
            if (w in transitiveVerbs && next.isNotBlank()) syntax += "«${tokens[i]}»: فعل متعدٍّ محتمل؛ الكلمة التالية قد تكون مفعولًا به إذا لم يمنع السياق."
            if (w.endsWith("ة") && i > 0) syntax += "«${tokens[i]}»: قد تكون نعتًا أو خبرًا أو اسمًا بحسب المطابقة والموقع."
        }
        if (syntax.isEmpty()) syntax += "لم تتوافر قرائن تركيبية كافية لإسناد مواقع تفصيلية بثقة."
        sections += AnalysisSection("التراكيب والإعراب المحتمل", syntax.distinct())

        val rhetoric = mutableListOf<String>()
        if (clean.contains("مثل") || clean.contains("كأن") || clean.contains("كـ")) rhetoric += "قرينة تشبيه محتملة: وجود أداة مثل «مثل/كأن/الكاف»؛ يلزم تحديد المشبّه والمشبّه به من السياق."
        if (clean.contains("لا") && clean.contains("بل")) rhetoric += "قد يظهر أسلوب إضراب أو مقابلة بحسب علاقة الجملتين."
        if (clean.contains("ليل") && (clean.contains("نهار") || clean.contains("صباح"))) rhetoric += "تقابل دلالي محتمل بين الليل والنهار/الصباح."
        if (clean.contains("الحياة") && clean.contains("الموت")) rhetoric += "طباق إيجاب محتمل بين «الحياة» و«الموت»."
        if (clean.contains("يضحك") && clean.contains("يبكي")) rhetoric += "تقابل دلالي بين «يضحك» و«يبكي»."
        if (rhetoric.isEmpty()) rhetoric += "لم تكشف القواعد اللفظية المحدودة عن محسّن بلاغي واضح؛ الاستعارة والكناية والمجاز تحتاج قراءة دلالية وسياقية، فلا يصح الجزم بغيابها."
        sections += AnalysisSection("البلاغة والصور البيانية", rhetoric)

        val vocab = wordsOnly.mapIndexedNotNull { i, w -> glossary[w]?.let { "«${tokens[i]}»: $it" } }
        sections += AnalysisSection("معاني المفردات", if (vocab.isEmpty()) listOf("لا توجد مفردات في القاموس المصغر الحالي؛ لا يُخترع معنى دون مصدر معجمي.") else vocab)
        val morph = wordsOnly.mapIndexedNotNull { i, w -> morphology[w]?.let { "«${tokens[i]}»: $it" } }
        sections += AnalysisSection("الصرف والاشتقاق", if (morph.isEmpty()) listOf("لم تتوفر مادة صرفية موثقة لهذه الكلمات في القاموس المصغر.") else morph)

        val meaning = when {
            wordsOnly.contains("العلم") && wordsOnly.contains("النور") -> "قد يصوّر النص العلم بوصفه مصدرًا للهداية والوضوح؛ وهذه قراءة أولية تتوقف على سياق النص الكامل."
            clean.contains("الأمل") -> "يدور النص على معنى الرجاء والتطلع إلى أمر محبوب، بحسب السياق."
            else -> "يُستخلص المعنى العام من العلاقات بين الكلمات، لكن النص الحالي لا يتيح تلخيصًا دلاليًا موثوقًا دون تخمين."
        }
        sections += AnalysisSection("المعنى العام والفكرة الأدبية", listOf(meaning))

        val arabicCount = wordsOnly.count { it.any { ch -> ch in '\u0621'..'\u064A' } }
        val summary = "تم فحص ${tokens.size} كلمة/علامة، منها ${arabicCount} وحدة تحتوي حروفًا عربية. أُنشئت ${sections.size} محاور تحليل."
        return AnalysisResult(summary, wordResults, "تنبيه علمي: هذا محرك قواعد ومعاجم محلي أولي، وليس محللًا نحويًا أو بلاغيًا شاملًا. النص غير المشكول قد يحتمل أكثر من وجه، والقواعد تعرض القرائن ولا تجزم بما لا يثبته السياق.", sections)
    }
}
