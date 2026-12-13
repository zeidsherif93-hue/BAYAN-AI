package com.bayanai.app

data class WordAnalysis(val word: String, val role: String, val explanation: String,
    val caseOrForm: String = "غير محسوم دون تشكيل وسياق أوسع",
    val root: String = "غير محدد آليًا", val pattern: String = "غير محدد آليًا",
    val meaning: String = "يحتاج إلى معجم وسياق")
data class DetailItem(val title: String, val detail: String)
data class AnalysisResult(val summary: String, val words: List<WordAnalysis>, val note: String,
    val syntax: List<DetailItem> = emptyList(), val morphology: List<DetailItem> = emptyList(),
    val rhetoric: List<DetailItem> = emptyList(), val vocabulary: List<DetailItem> = emptyList(),
    val literaryReading: String = "")

/** محرك قواعد محلي إرشادي؛ لا يدّعي الإعراب أو البلاغة القطعية. */
object ArabicAnalyzer {
    private val prepositions = setOf("في","من","إلى","على","عن","ب","ل","ك","حتى","منذ","مع","رب")
    private val particles = setOf("هل","لم","لن","لا","ما","قد","سوف","إن","أن","كأن","لكن","ليت","لعل","ثم","و","ف","أو","بل")
    private val nasikhParticles = setOf("إن","أن","كأن","لكن","ليت","لعل")
    private val nasikhVerbs = setOf("كان","أصبح","صار","ليس","بات","ظل","أمسى","أضحى")
    private val pronouns = setOf("أنا","نحن","أنت","أنتِ","أنتم","أنتن","هو","هي","هما","هم","هن")
    private val pastVerbs = setOf("ذهب","كتب","قرأ","درس","فهم","قال","جاء","عاد","نجح","عمل","خلق","رأى","سمع","عرف","أحب","وقف","سار","بنى","فتح","غاب","طلع","أشرق","بكى","ضحك")
    private val presentVerbs = setOf("يذهب","يكتب","يقرأ","يدرس","يفهم","يقول","يجيء","يعود","ينجح","يعمل","يخلق","يرى","يسمع","يعرف","يحب","يقف","يسير","يبني","يفتح","يشرق")
    private val meanings = mapOf(
        "العلم" to "المعرفة وإدراك الشيء على حقيقته؛ وقد يأتي بمعنى الراية بحسب السياق.",
        "النور" to "الضياء، ويستعمل مجازًا للهداية أو البيان.",
        "الليل" to "الفترة من غروب الشمس إلى الفجر، وقد يرمز إلى السكون أو الشدة.",
        "الصبح" to "أول النهار، وقد يوحي بالبداية والانكشاف.",
        "القلب" to "عضو يضخ الدم، ويأتي كناية عن العاطفة أو مركز الوعي.",
        "الحياة" to "ضد الموت، وتستعمل للدلالة على النشاط والتجدد.",
        "الأمل" to "توقع الخير والرغبة فيه.",
        "الحب" to "الميل الوجداني والمودة.",
        "الحق" to "الصواب والثابت، وضد الباطل.",
        "الحرية" to "الخلاص من القيد والقدرة على الاختيار ضمن المسؤولية.",
        "الطريق" to "المسلك، وقد يدل على المنهج أو السبيل.",
        "البحر" to "الماء الكثير، وقد يستعار للسعة أو الغزارة."
    )

    fun analyze(input: String): AnalysisResult {
        val clean = input.trim()
        if (clean.isEmpty()) return AnalysisResult("اكتب نصًا عربيًا لبدء التحليل.", emptyList(), "")
        val tokens = Regex("[\\u0621-\\u064A\\u064B-\\u065F\\u0670\\u0640]+|[^\\s]+")
            .findAll(clean).map { it.value }.toList()
        val normalized = tokens.map(::normalize)
        val words = tokens.mapIndexed { index, original ->
            val w = normalized[index]
            val (role, explanation, case) = classify(w, normalized.getOrNull(index - 1).orEmpty(), index)
            WordAnalysis(original, role, explanation, case, rootHint(w), patternHint(w),
                meanings[w] ?: "لا تتوافر دلالة موثقة لهذه المفردة في القاموس المحلي المصغر؛ يتحدد معناها من السياق.")
        }
        val arabic = normalized.filter { it.any { c -> c in '\u0621'..'\u064A' } }
        val clauses = clean.split(Regex("[،؛.!؟:\\n]+")).map { it.trim() }.filter { it.isNotEmpty() }
        val syntax = buildList {
            add(DetailItem("نوع النص", if (clean.contains('؟')) "يتضمن استفهامًا ظاهرًا." else "لم تظهر علامة استفهام صريحة؛ تحديد الخبر والإنشاء يحتاج إلى فحص السياق."))
            add(DetailItem("الجمل والتراكيب", if (clauses.isEmpty()) "لم ترصد جمل واضحة." else clauses.mapIndexed { i, s -> "الجملة ${i + 1}: $s" }.joinToString("\n")))
            val prep = words.filter { normalize(it.word) in prepositions }
            if (prep.isNotEmpty()) add(DetailItem("حروف الجر وشبه الجملة", prep.joinToString("؛ ") { "${it.word}: يجر الاسم بعده عند اكتمال التركيب." }))
            val nasikh = words.filter { normalize(it.word) in nasikhParticles || normalize(it.word) in nasikhVerbs }
            if (nasikh.isNotEmpty()) add(DetailItem("النواسخ", nasikh.joinToString("؛ ") { "${it.word}: قد يعمل عمل الناسخ؛ يلزم تعيين الاسم والخبر." }))
            add(DetailItem("مواقع الجمل", "تحديد محل الجملة من الإعراب (رفعًا أو نصبًا أو جرًا أو لا محل لها) يحتاج إلى تحليل الروابط والسياق الكامل؛ لا يصدر المحرك حكمًا غير موثوق."))
        }
        val morphology = arabic.distinct().take(40).map { w ->
            DetailItem(w, "الجذر التقريبي: ${rootHint(w)}. البنية/الوزن المحتمل: ${patternHint(w)}. تخمين أولي لا يغني عن معجم صرفي.")
        }
        val vocabulary = arabic.distinct().take(40).map { w ->
            DetailItem(w, meanings[w] ?: "لا يوجد تعريف موثق في المعجم المصغر؛ افحص معناها وفق السياق.")
        }
        val rhetoric = detectRhetoric(normalized)
        val literary = "يتكون النص من ${clauses.size} مقطع/جملة ظاهرة و${arabic.size} مفردة عربية تقريبًا. استنتاج الفكرة العامة والغرض الأدبي بدقة يتطلب النص الكامل والسياق؛ لذلك لا ينسب المحرك قصدًا للكاتب دون قرينة."
        return AnalysisResult(
            "فُحصت ${tokens.size} وحدة نصية، منها ${arabic.size} مفردة عربية تقريبًا. أُعدّت أقسام الإعراب الإرشادي والتراكيب والصرف والبلاغة والمفردات والقراءة الأدبية.",
            words,
            "تنبيه علمي: هذا محرك قواعد محلي وليس ذكاءً اصطناعيًا ولا معربًا شاملًا. قد تتعدد أوجه الإعراب والدلالة والبلاغة؛ لا يعتمد إلا ما تؤيده القرائن، ويُذكر عدم اليقين صراحة.",
            syntax, morphology, rhetoric, vocabulary, literary
        )
    }

    private fun classify(w: String, prev: String, index: Int): Triple<String,String,String> = when {
        w.isBlank() || w.all { !it.isLetterOrDigit() } -> Triple("علامة ترقيم","تفصل أجزاء النص أو تحدد نبرته.","ليست محلًا للإعراب.")
        w in prepositions -> Triple("حرف جر","يدخل على الاسم فيجره، ويكوّن معه شبه جملة.","الاسم بعده مجرور غالبًا؛ العلامة بحسب نوع الاسم.")
        w in nasikhParticles -> Triple("حرف ناسخ","من أخوات إنّ؛ تنصب الاسم وترفع الخبر عند تحقق عملها.","اسمها منصوب وخبرها مرفوع.")
        w in nasikhVerbs -> Triple("فعل ناسخ","من أخوات كان؛ ترفع الاسم وتنصب الخبر عند عملها.","اسمها مرفوع وخبرها منصوب.")
        w in pronouns -> Triple("ضمير منفصل","ضمير ظاهر، ويتحدد موقعه من عمل الجملة.","مبني؛ قد يقع في محل رفع أو نصب أو جر.")
        w in pastVerbs -> Triple("فعل ماضٍ محتمل","قرينة معجمية على الماضي؛ يلزم فحص الفاعل والضمائر.","مبني غالبًا؛ تتأثر علامة البناء بالضمائر.")
        w in presentVerbs || (w.startsWith("ي") && w.length >= 3) -> Triple("فعل مضارع محتمل","صيغة تبدأ بأحد أحرف المضارعة؛ قد تكون فعلًا مضارعًا.","مرفوع ما لم يسبقه ناصب أو جازم.")
        w in particles -> Triple("حرف/أداة","أداة ربط أو نفي أو استفهام أو عطف؛ يتحدد عملها بحسب نوعها.","مبني غالبًا.")
        prev in prepositions -> Triple("اسم بعد حرف جر محتمل","قد يكون مجرورًا بالحرف السابق إذا اتصل به في التركيب.","الجر محتمل؛ العلامة غير محسومة.")
        prev in nasikhParticles -> Triple("اسم حرف ناسخ محتمل","قد يكون اسم الحرف الناسخ إذا اتصل به التركيب.","النصب محتمل.")
        prev in nasikhVerbs -> Triple("اسم فعل ناسخ محتمل","قد يكون اسم الفعل الناسخ إذا اتصل به التركيب.","الرفع محتمل.")
        w.startsWith("ال") -> Triple("اسم معرّف محتمل","دخول (الـ) قرينة تعريف، ولا تحدد الوظيفة النحوية.","الموقع يتحدد من الجملة.")
        w.endsWith("ون") || w.endsWith("ين") || w.endsWith("ات") -> Triple("صيغة جمع محتملة","النهاية قد تشير إلى جمع سالم أو بنية أخرى.","العلامة تتوقف على نوع الجمع وموقعه.")
        index == 0 -> Triple("مبتدأ/فاعل/جزء افتتاحي محتمل","الكلمة في صدر النص؛ قد تكون مبتدأ أو فعلًا أو جزءًا من تركيب.","لا يمكن الحسم دون بقية الجملة.")
        else -> Triple("مفردة تحتاج إلى السياق","القرائن المحلية لا تكفي لتحديد نوعها أو وظيفتها.","غير محسوم دون تشكيل وسياق.")
    }

    private fun detectRhetoric(words: List<String>): List<DetailItem> {
        val out = mutableListOf<DetailItem>()
        listOf("ليل" to "نهار","الليل" to "النهار","الحياة" to "الموت","الموت" to "الحياة","الحق" to "الباطل","النور" to "الظلام","قريب" to "بعيد").forEach { (a,b) ->
            if (a in words && b in words) out += DetailItem("طباق محتمل: $a / $b","اجتماع لفظين متضادين قد يبرز المعنى بالتضاد؛ يلزم التحقق من السياق.")
        }
        if (words.count { it == "و" } >= 2) out += DetailItem("تكرار حرف العطف","تكرار الواو ظاهر وقد يحقق تراكمًا أو إيقاعًا، لكنه ليس جناسًا أو سجعًا بذاته.")
        words.filter { it.length > 2 }.groupingBy { it }.eachCount().filterValues { it > 1 }.forEach { (w,n) ->
            out += DetailItem("تكرار لفظي: $w","تكرر اللفظ $n مرات؛ قد يؤدي وظيفة توكيدية أو إيقاعية بحسب السياق.")
        }
        if (out.isEmpty()) out += DetailItem("لا توجد صورة مؤكدة آليًا","لم ترصد القواعد المحدودة طباقًا أو تكرارًا واضحًا. عدم الرصد لا يعني غياب الصورة البلاغية.")
        out += DetailItem("حدود الكشف البلاغي","التشبيه والاستعارة التصريحية والمكنية والكناية والمجاز المرسل والجناس والسجع تحتاج إلى فهم دلالي وصوتي وسياق أوسع؛ لا ينسبها المحرك للنص بلا قرينة.")
        return out
    }

    private fun normalize(value: String) = value.trim().trim('،','؛','.', '؟','!',':','(',')','"','«','»','[',']','ـ')
        .replace(Regex("[\\u064B-\\u065F\\u0670]"), "")
    private fun rootHint(word: String): String {
        val s = word.removePrefix("ال").replace(Regex("^(و|ف|ب|ك|ل)"), "")
            .replace(Regex("(هما|هم|هن|ها|ه|ك|ي|نا|ون|ين|ات|ة|ا)$"), "")
        return if (s.length in 3..4) s else "غير محسوم من الصيغة وحدها"
    }
    private fun patternHint(w: String) = when {
        w.startsWith("ال") -> "اسم دخلت عليه أداة التعريف"
        w.startsWith("است") -> "صيغة مزيدة محتملة على وزن استفعل"
        w.startsWith("م") && w.length >= 4 -> "قد تكون اسم مكان/زمان/مفعول أو مصدرًا ميميًا"
        w.endsWith("ون") -> "نهاية جمع مذكر سالم محتملة"
        w.endsWith("ات") -> "نهاية جمع مؤنث سالم محتملة"
        else -> "لا يمكن تعيين الوزن دون جذر موثوق"
    }
}
