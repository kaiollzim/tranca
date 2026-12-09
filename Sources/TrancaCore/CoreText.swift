import Foundation

/// Textos que o guardião também precisa conhecer: erros das regras e a frase de remoção.
/// Ordem dos idiomas: pt, en, es, zh, hi, ar, fr, ru, ja, de.
public enum CoreText {
    public static let languages = ["pt", "en", "es", "zh", "hi", "ar", "fr", "ru", "ja", "de"]

    static func index(_ lang: String) -> Int { languages.firstIndex(of: lang) ?? 0 }

    public static func error(_ code: String, args: [String], lang: String) -> String {
        guard let row = errors[code] else { return code }
        return format(row[index(lang)], args)
    }

    public static func days(_ n: Int, lang: String) -> String {
        let i = index(lang)
        if lang == "ru" {
            let m10 = n % 10, m100 = n % 100
            if m10 == 1 && m100 != 11 { return "\(n) день" }
            if (2...4).contains(m10) && !(12...14).contains(m100) { return "\(n) дня" }
            return "\(n) дней"
        }
        return format((n == 1 ? dayOne : dayOther)[i], ["\(n)"])
    }

    /// Com o porquê da pessoa, quando ela escreveu um; senão, uma frase sobre a vontade passar.
    public static func removalPhrase(domain: String, why: String?, lang: String) -> String {
        if let w = why?.trimmingCharacters(in: .whitespacesAndNewlines), !w.isEmpty {
            return format(phraseWhy[index(lang)], [domain, w])
        }
        return format(phrase[index(lang)], [domain])
    }

    /// Troca %@ e %1$@/%2$@ pelos argumentos, em ordem ou pela posição.
    public static func format(_ template: String, _ args: [String]) -> String {
        var out = template
        for (i, a) in args.enumerated() { out = out.replacingOccurrences(of: "%\(i + 1)$@", with: a) }
        for a in args {
            guard let r = out.range(of: "%@") else { break }
            out.replaceSubrange(r, with: a)
        }
        return out
    }

    static let dayOne = ["%@ dia", "%@ day", "%@ día", "%@ 天", "%@ दिन", "%@ يوم", "%@ jour", "%@ день", "%@日", "%@ Tag"]
    static let dayOther = ["%@ dias", "%@ days", "%@ días", "%@ 天", "%@ दिन", "%@ أيام", "%@ jours", "%@ дней", "%@日", "%@ Tage"]

    /// Sem apóstrofo curvo nem aspas: tudo que entra aqui precisa ser fácil de digitar.
    static let phrase = [
        "Eu escolho tirar %@ da minha proteção. Sei que a vontade passa em poucos minutos.",
        "I choose to remove %@ from my protection. I know the urge passes in a few minutes.",
        "Elijo quitar %@ de mi protección. Sé que las ganas pasan en pocos minutos.",
        "我选择将 %@ 移出我的防护。我知道这股冲动几分钟就会过去。",
        "मैं %@ को अपनी सुरक्षा से हटाना चुनता हूँ। मुझे पता है कि तलब कुछ ही मिनटों में चली जाती है।",
        "أختار إزالة %@ من حمايتي. أعلم أن الرغبة تزول خلال دقائق.",
        "Je choisis de retirer %@ de ma protection. Je sais que cette envie passe en quelques minutes.",
        "Я решаю убрать %@ из защиты. Я знаю, что желание проходит за несколько минут.",
        "私は%@を保護から外すことを選びます。衝動は数分でおさまると知っています。",
        "Ich entscheide mich, %@ aus meinem Schutz zu nehmen. Ich weiß, dass der Drang in ein paar Minuten vergeht.",
    ]

    static let phraseWhy = [
        "Eu escolho tirar %1$@ da minha proteção. Quando instalei o Tranca, eu disse: %2$@",
        "I choose to remove %1$@ from my protection. When I installed Tranca, I said: %2$@",
        "Elijo quitar %1$@ de mi protección. Cuando instalé Tranca, dije: %2$@",
        "我选择将 %1$@ 移出我的防护。安装 Tranca 时,我说过:%2$@",
        "मैं %1$@ को अपनी सुरक्षा से हटाना चुनता हूँ। Tranca इंस्टॉल करते समय मैंने कहा था: %2$@",
        "أختار إزالة %1$@ من حمايتي. عندما ثبّتُّ Tranca قلت: %2$@",
        "Je choisis de retirer %1$@ de ma protection. En installant Tranca, je me suis dit : %2$@",
        "Я решаю убрать %1$@ из защиты. Когда я ставил Tranca, я написал: %2$@",
        "私は%1$@を保護から外すことを選びます。Trancaを入れたとき、私はこう書きました:%2$@",
        "Ich entscheide mich, %1$@ aus meinem Schutz zu nehmen. Als ich Tranca installiert habe, schrieb ich: %2$@",
    ]

    static let errors: [String: [String]] = [
        "name_required": ["Dá um nome pra lista.", "Give the list a name.", "Ponle un nombre a la lista.", "请为列表命名。", "सूची को नाम दें।", "أعطِ القائمة اسمًا.", "Donnez un nom à la liste.", "Назовите список.", "リストに名前を付けてください。", "Gib der Liste einen Namen."],
        "sites_required": ["Adiciona pelo menos um site.", "Add at least one site.", "Añade al menos un sitio.", "请至少添加一个网站。", "कम से कम एक साइट जोड़ें।", "أضف موقعًا واحدًا على الأقل.", "Ajoutez au moins un site.", "Добавьте хотя бы один сайт.", "サイトを1つ以上追加してください。", "Füge mindestens eine Seite hinzu."],
        "day_required": ["Escolhe pelo menos um dia.", "Pick at least one day.", "Elige al menos un día.", "请至少选择一天。", "कम से कम एक दिन चुनें।", "اختر يومًا واحدًا على الأقل.", "Choisissez au moins un jour.", "Выберите хотя бы один день.", "1日以上選んでください。", "Wähle mindestens einen Tag."],
        "list_not_found": ["Lista não encontrada.", "List not found.", "Lista no encontrada.", "找不到列表。", "सूची नहीं मिली।", "القائمة غير موجودة.", "Liste introuvable.", "Список не найден.", "リストが見つかりません。", "Liste nicht gefunden."],
        "list_locked_rules": ["A lista está trancada agora. Dá pra mudar horário e cota quando ela liberar.", "The list is locked right now. You can change its schedule and allowance once it unlocks.", "La lista está bloqueada ahora. Podrás cambiar horario y cupo cuando se libere.", "列表正在锁定中。解锁后才能修改时间表和额度。", "सूची अभी बंद है। खुलने पर समय और कोटा बदल सकते हैं।", "القائمة مقفلة الآن. يمكنك تغيير الجدول والحصة عند فتحها.", "La liste est verrouillée. Vous pourrez changer horaires et quota quand elle se libérera.", "Список сейчас закрыт. Расписание и лимит можно поменять, когда он откроется.", "リストは現在ロック中です。解除後にスケジュールと枠を変更できます。", "Die Liste ist gerade gesperrt. Zeitplan und Kontingent kannst du ändern, sobald sie frei ist."],
        "addiction_list_not_empty": ["Lista de vício só some quando estiver vazia. Cada site sai com pedido de 72 h.", "An addiction list can only be deleted when empty. Each site leaves through a 72-hour request.", "Una lista de adicción solo se borra vacía. Cada sitio sale con una solicitud de 72 h.", "成瘾列表清空后才能删除。每个网站都需通过 72 小时申请移除。", "लत की सूची खाली होने पर ही हटेगी। हर साइट 72 घंटे के अनुरोध से हटती है।", "لا تُحذف قائمة الإدمان إلا وهي فارغة. كل موقع يخرج بطلب مدته 72 ساعة.", "Une liste d’addiction ne se supprime que vide. Chaque site sort via une demande de 72 h.", "Список зависимости удаляется только пустым. Каждый сайт убирается через заявку на 72 ч.", "依存リストは空にしないと削除できません。各サイトは72時間の申請で外します。", "Eine Suchtliste lässt sich nur leer löschen. Jede Seite geht über einen 72-Std.-Antrag."],
        "list_locked": ["A lista está trancada agora.", "The list is locked right now.", "La lista está bloqueada ahora.", "列表正在锁定中。", "सूची अभी बंद है।", "القائمة مقفلة الآن.", "La liste est verrouillée.", "Список сейчас закрыт.", "リストは現在ロック中です。", "Die Liste ist gerade gesperrt."],
        "not_a_site": ["Esse endereço não parece um site.", "That doesn’t look like a website.", "Esa dirección no parece un sitio.", "这看起来不像网址。", "यह पता किसी साइट जैसा नहीं लगता।", "هذا العنوان لا يبدو موقعًا.", "Cette adresse ne ressemble pas à un site.", "Это не похоже на адрес сайта.", "サイトのアドレスではないようです。", "Das sieht nicht nach einer Webseite aus."],
        "invalid_site": ["“%@” não parece um site.", "“%@” doesn’t look like a website.", "“%@” no parece un sitio.", "“%@”看起来不像网址。", "“%@” साइट जैसा नहीं लगता।", "«%@» لا يبدو موقعًا.", "« %@ » ne ressemble pas à un site.", "«%@» не похоже на сайт.", "「%@」はサイトではないようです。", "„%@“ sieht nicht nach einer Webseite aus."],
        "addiction_removal_only": ["Site de vício só sai com um pedido de 72 horas.", "An addiction site only leaves through a 72-hour request.", "Un sitio de adicción solo sale con una solicitud de 72 horas.", "成瘾网站只能通过 72 小时申请移除。", "लत वाली साइट सिर्फ़ 72 घंटे के अनुरोध से हटती है।", "موقع الإدمان لا يخرج إلا بطلب مدته 72 ساعة.", "Un site d’addiction ne sort que via une demande de 72 heures.", "Сайт зависимости убирается только через заявку на 72 часа.", "依存サイトは72時間の申請でしか外せません。", "Eine Sucht-Seite geht nur über einen 72-Stunden-Antrag."],
        "list_locked_add_only": ["A lista está trancada agora. Dá pra adicionar, mas não tirar.", "The list is locked right now. You can add, but not remove.", "La lista está bloqueada ahora. Puedes añadir, pero no quitar.", "列表正在锁定中,只能添加不能移除。", "सूची अभी बंद है। जोड़ सकते हैं, हटा नहीं सकते।", "القائمة مقفلة الآن. يمكنك الإضافة لا الإزالة.", "La liste est verrouillée. Vous pouvez ajouter, pas retirer.", "Список закрыт. Добавлять можно, удалять нельзя.", "リストはロック中。追加はできますが、削除はできません。", "Die Liste ist gesperrt. Hinzufügen ja, entfernen nein."],
        "pick_distraction_list": ["Escolhe pelo menos uma lista de distração.", "Pick at least one distraction list.", "Elige al menos una lista de distracción.", "请至少选择一个分心列表。", "कम से कम एक भटकाव सूची चुनें।", "اختر قائمة تشتيت واحدة على الأقل.", "Choisissez au moins une liste de distraction.", "Выберите хотя бы один список отвлечений.", "気晴らしリストを1つ以上選んでください。", "Wähle mindestens eine Ablenkungsliste."],
        "invalid_duration": ["Escolhe entre 5 minutos e 7 dias.", "Choose between 5 minutes and 7 days.", "Elige entre 5 minutos y 7 días.", "请选择 5 分钟到 7 天之间。", "5 मिनट से 7 दिन के बीच चुनें।", "اختر بين 5 دقائق و7 أيام.", "Choisissez entre 5 minutes et 7 jours.", "Выберите от 5 минут до 7 дней.", "5分から7日のあいだで選んでください。", "Wähle zwischen 5 Minuten und 7 Tagen."],
        "not_distraction_site": ["Esse site não está numa lista de distração.", "That site isn’t in a distraction list.", "Ese sitio no está en una lista de distracción.", "该网站不在分心列表中。", "यह साइट किसी भटकाव सूची में नहीं है।", "هذا الموقع ليس في قائمة تشتيت.", "Ce site n’est dans aucune liste de distraction.", "Этого сайта нет в списке отвлечений.", "そのサイトは気晴らしリストにありません。", "Diese Seite ist in keiner Ablenkungsliste."],
        "addiction_no_grant": ["Site de vício não libera por um tempo.", "Addiction sites can’t be unlocked temporarily.", "Los sitios de adicción no se pueden desbloquear temporalmente.", "成瘾网站不能临时放行。", "लत वाली साइटें कुछ देर के लिए भी नहीं खुल सकतीं।", "لا يمكن فتح مواقع الإدمان ولو مؤقتًا.", "Impossible de débloquer temporairement un site d’addiction.", "Сайты зависимости нельзя открыть временно.", "依存サイトは一時解除できません。", "Sucht-Seiten lassen sich nicht vorübergehend freigeben."],
        "already_free": ["Esse site já está livre agora.", "That site is already free right now.", "Ese sitio ya está libre ahora.", "该网站现在已经可以访问。", "यह साइट अभी पहले से खुली है।", "هذا الموقع متاح الآن بالفعل.", "Ce site est déjà libre.", "Этот сайт уже открыт.", "そのサイトは今すでに使えます。", "Diese Seite ist gerade schon frei."],
        "no_quota": ["Essa lista não tem cota. Ela só libera quando o horário acabar.", "This list has no allowance. It only unlocks when the schedule ends.", "Esta lista no tiene cupo. Solo se libera cuando termina el horario.", "该列表没有额度,只有时间表结束才会解锁。", "इस सूची में कोटा नहीं है। समय खत्म होने पर ही खुलेगी।", "هذه القائمة بلا حصة. تُفتح فقط عند انتهاء الجدول.", "Cette liste n’a pas de quota. Elle ne se libère qu’à la fin de l’horaire.", "У этого списка нет лимита. Он откроется только по окончании расписания.", "このリストには枠がありません。スケジュール終了まで解除されません。", "Diese Liste hat kein Kontingent. Sie wird erst nach dem Zeitplan frei."],
        "reason_short": ["Escreve pra quê, com pelo menos %@ letras.", "Write what for, at least %@ characters.", "Escribe para qué, con al menos %@ letras.", "请写下用途,至少 %@ 个字。", "किसलिए, कम से कम %@ अक्षरों में लिखें।", "اكتب السبب، %@ أحرف على الأقل.", "Écrivez pourquoi, au moins %@ caractères.", "Напишите зачем, минимум %@ символов.", "何のためか%@文字以上で書いてください。", "Schreib wofür, mindestens %@ Zeichen."],
        "grant_in_progress": ["Já tem uma liberação desse site em andamento.", "There’s already an unlock in progress for this site.", "Ya hay un desbloqueo en curso para este sitio.", "该网站已有一次放行正在进行。", "इस साइट को खोलने का अनुरोध पहले से चल रहा है।", "يوجد بالفعل فتح جارٍ لهذا الموقع.", "Un déblocage est déjà en cours pour ce site.", "Для этого сайта уже идёт открытие.", "このサイトはすでに解除中です。", "Für diese Seite läuft schon eine Freigabe."],
        "quota_left": ["Sobram %@ min da cota de hoje.", "%@ min of today’s allowance left.", "Quedan %@ min del cupo de hoy.", "今日额度还剩 %@ 分钟。", "आज के कोटे में %@ मिनट बाकी।", "بقي %@ د من حصة اليوم.", "Il reste %@ min de quota aujourd’hui.", "Осталось %@ мин лимита на сегодня.", "今日の枠は残り%@分です。", "Noch %@ Min. vom heutigen Kontingent."],
        "not_addiction_site": ["Esse site não está numa lista de vício.", "That site isn’t in an addiction list.", "Ese sitio no está en una lista de adicción.", "该网站不在成瘾列表中。", "यह साइट किसी लत वाली सूची में नहीं है।", "هذا الموقع ليس في قائمة إدمان.", "Ce site n’est dans aucune liste d’addiction.", "Этого сайта нет в списке зависимости.", "そのサイトは依存リストにありません。", "Diese Seite ist in keiner Suchtliste."],
        "removal_reason_short": ["Escreve o motivo com pelo menos %@ letras.", "Write your reason with at least %@ characters.", "Escribe el motivo con al menos %@ letras.", "请写下理由,至少 %@ 个字。", "कम से कम %@ अक्षरों में कारण लिखें।", "اكتب السبب بـ%@ حرفًا على الأقل.", "Écrivez la raison en au moins %@ caractères.", "Напишите причину, минимум %@ символов.", "理由を%@文字以上で書いてください。", "Schreib den Grund mit mindestens %@ Zeichen."],
        "removal_exists": ["Já existe um pedido pra esse site.", "There’s already a request for this site.", "Ya existe una solicitud para este sitio.", "该网站已有一个申请。", "इस साइट के लिए अनुरोध पहले से है।", "يوجد طلب لهذا الموقع بالفعل.", "Une demande existe déjà pour ce site.", "Для этого сайта заявка уже есть.", "このサイトにはすでに申請があります。", "Für diese Seite gibt es schon einen Antrag."],
        "removal_not_found": ["Pedido não encontrado.", "Request not found.", "Solicitud no encontrada.", "找不到申请。", "अनुरोध नहीं मिला।", "الطلب غير موجود.", "Demande introuvable.", "Заявка не найдена.", "申請が見つかりません。", "Antrag nicht gefunden."],
        "removal_wait": ["Ainda faltam %@.", "%@ still to go.", "Aún faltan %@.", "还剩 %@。", "अभी %@ बाकी है।", "بقي %@.", "Encore %@.", "Осталось %@.", "あと%@です。", "Noch %@."],
        "lapse_none": ["Não tem lapso pra revisar.", "There’s no lapse to look back on.", "No hay ninguna recaída que revisar.", "没有需要回顾的失误。", "देखने के लिए कोई चूक नहीं है।", "لا توجد زلّة لمراجعتها.", "Aucun écart à revoir.", "Нет срыва, который нужно разобрать.", "振り返る失敗はありません。", "Es gibt keinen Ausrutscher zum Anschauen."],
        "phrase_mismatch": ["A frase não confere. Digita de novo, igualzinho ao texto acima.", "The sentence doesn’t match. Type it again exactly as shown.", "La frase no coincide. Escríbela de nuevo tal como aparece.", "这句话不一致。请照上面的文字重新输入。", "वाक्य मेल नहीं खाता। ऊपर दिखे जैसा ही दोबारा लिखें।", "الجملة غير مطابقة. اكتبها مجددًا كما هي بالأعلى.", "La phrase ne correspond pas. Retapez-la exactement comme affichée.", "Фраза не совпадает. Наберите её ещё раз точно как выше.", "文が一致しません。上の文のとおりにもう一度入力してください。", "Der Satz stimmt nicht. Tippe ihn genau wie oben noch einmal."],
    ]
}

public struct RuleError: Error, LocalizedError, Equatable {
    public let code: String
    public let args: [String]
    public init(_ code: String, _ args: [String] = []) { self.code = code; self.args = args }
    public var message: String { CoreText.error(code, args: args, lang: "pt") }
    public var errorDescription: String? { message }
}
