// Gerado por scripts/icons/gen_swift.py a partir de Design/icons/icons.json. Não edite à mão.
import SwiftUI

/// Os ícones do Tranca, desenhados no grid de 24 em duas camadas.
enum TrIcon: String, CaseIterable {
    /// Início
    case navHome = "nav-home"
    /// Listas
    case navLists = "nav-lists"
    /// Bloquear
    case navBlock = "nav-block"
    /// Relatório
    case navReport = "nav-report"
    /// Resisti
    case metricResisted = "metric-resisted"
    /// Tempo recuperado
    case metricRecovered = "metric-recovered"
    /// Dar uma volta
    case actWalk = "act-walk"
    /// Beber água
    case actWater = "act-water"
    /// Mandar mensagem
    case actMessage = "act-message"
    /// Respirar
    case actBreathe = "act-breathe"
    /// Tomar banho
    case actShower = "act-shower"
    /// Ler
    case actRead = "act-read"
    /// Fechar
    case close = "close"
    /// Marca de recaída
    case x = "x"
    /// Confirmar
    case check = "check"
    /// Feito
    case checkCircle = "check-circle"
    /// Abrir
    case chevronDown = "chevron-down"
    /// Fechar seção
    case chevronUp = "chevron-up"
    /// Voltar
    case chevronLeft = "chevron-left"
    /// Avançar
    case chevronRight = "chevron-right"
    /// Escolher
    case chevronUpDown = "chevron-up-down"
    /// Adicionar
    case plus = "plus"
    /// Buscar
    case search = "search"
    /// Apagar
    case trash = "trash"
    /// Destrancado
    case lockOpen = "lock-open"
    /// Tirar
    case minusCircle = "minus-circle"
    /// Atenção
    case exclamationCircle = "exclamation-circle"
    /// Aviso
    case exclamationTriangle = "exclamation-triangle"
    /// Site
    case globe = "globe"
    /// Escondido
    case eyeSlash = "eye-slash"
    /// Dica
    case lightbulb = "lightbulb"
    /// Citação
    case quote = "quote"
    /// Folha
    case leaf = "leaf"
    /// Cartão
    case cardText = "card-text"
}

extension TrIcon {
    /// Corpo (a massa, em tom fraco) e detalhe (o que identifica o ícone), no grid de 24.
    var layers: (base: [Path], detail: [Path]) { Self.cache[self]! }

    private static let cache = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.build()) })

    private func build() -> (base: [Path], detail: [Path]) {
        switch self {
        case .navHome:
            return (
                base: [Path { p in p.move(to: .init(x: 11.3, y: 2.7)); p.addCurve(to: .init(x: 12.7, y: 2.7), control1: .init(x: 11.751, y: 2.531), control2: .init(x: 12.249, y: 2.531)); p.addLine(to: .init(x: 19.3, y: 5.1)); p.addCurve(to: .init(x: 20.5, y: 6.9), control1: .init(x: 20.1, y: 5.4), control2: .init(x: 20.5, y: 6.1)); p.addLine(to: .init(x: 20.5, y: 11.5)); p.addCurve(to: .init(x: 12.6, y: 21.4), control1: .init(x: 20.5, y: 16), control2: .init(x: 17.4, y: 19.8)); p.addCurve(to: .init(x: 11.4, y: 21.4), control1: .init(x: 12.209, y: 21.523), control2: .init(x: 11.791, y: 21.523)); p.addCurve(to: .init(x: 3.5, y: 11.5), control1: .init(x: 6.6, y: 19.8), control2: .init(x: 3.5, y: 16)); p.addLine(to: .init(x: 3.5, y: 6.9)); p.addCurve(to: .init(x: 4.7, y: 5.1), control1: .init(x: 3.5, y: 6.1), control2: .init(x: 3.9, y: 5.4)); p.closeSubpath() }],
                detail: [Path { p in p.move(to: .init(x: 11.4, y: 6.8)); p.addCurve(to: .init(x: 12.6, y: 6.8), control1: .init(x: 11.785, y: 6.644), control2: .init(x: 12.215, y: 6.644)); p.addLine(to: .init(x: 16, y: 8.1)); p.addCurve(to: .init(x: 17, y: 9.5), control1: .init(x: 16.6, y: 8.3), control2: .init(x: 17, y: 8.9)); p.addLine(to: .init(x: 17, y: 11.6)); p.addCurve(to: .init(x: 12.5, y: 17.7), control1: .init(x: 17, y: 14.3), control2: .init(x: 15.2, y: 16.6)); p.addCurve(to: .init(x: 11.5, y: 17.7), control1: .init(x: 12.18, y: 17.833), control2: .init(x: 11.82, y: 17.833)); p.addCurve(to: .init(x: 7, y: 11.6), control1: .init(x: 8.8, y: 16.6), control2: .init(x: 7, y: 14.3)); p.addLine(to: .init(x: 7, y: 9.5)); p.addCurve(to: .init(x: 8, y: 8.1), control1: .init(x: 7, y: 8.9), control2: .init(x: 7.4, y: 8.3)); p.closeSubpath() }]
            )
        case .navLists:
            return (
                base: [Path(roundedRect: CGRect(x: 3.5, y: 3.5, width: 17, height: 17), cornerRadius: 3.2)],
                detail: [Path(ellipseIn: CGRect(x: 6.5, y: 6.7, width: 2.6, height: 2.6)),
                         Path(roundedRect: CGRect(x: 10.3, y: 6.95, width: 6.7, height: 2.1), cornerRadius: 1.05),
                         Path(ellipseIn: CGRect(x: 6.5, y: 10.7, width: 2.6, height: 2.6)),
                         Path(roundedRect: CGRect(x: 10.3, y: 10.95, width: 6.7, height: 2.1), cornerRadius: 1.05),
                         Path(ellipseIn: CGRect(x: 6.5, y: 14.7, width: 2.6, height: 2.6)),
                         Path(roundedRect: CGRect(x: 10.3, y: 14.95, width: 4.6, height: 2.1), cornerRadius: 1.05)]
            )
        case .navBlock:
            return (
                base: [Path(roundedRect: CGRect(x: 4, y: 10, width: 16, height: 11.5), cornerRadius: 3.2)],
                detail: [Path { p in p.move(to: .init(x: 8, y: 10.6)); p.addLine(to: .init(x: 8, y: 8)); p.addCurve(to: .init(x: 12, y: 4), control1: .init(x: 8, y: 5.791), control2: .init(x: 9.791, y: 4)); p.addCurve(to: .init(x: 16, y: 8), control1: .init(x: 14.209, y: 4), control2: .init(x: 16, y: 5.791)); p.addLine(to: .init(x: 16, y: 10.6)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 10.2, y: 13, width: 3.6, height: 3.6)),
                         Path(roundedRect: CGRect(x: 11.05, y: 15, width: 1.9, height: 3.4), cornerRadius: 0.95)]
            )
        case .navReport:
            return (
                base: [Path(roundedRect: CGRect(x: 3.5, y: 3.5, width: 17, height: 17), cornerRadius: 3.2)],
                detail: [Path(roundedRect: CGRect(x: 6.6, y: 11.5, width: 2.6, height: 5.5), cornerRadius: 1.3),
                         Path(roundedRect: CGRect(x: 10.7, y: 7, width: 2.6, height: 10), cornerRadius: 1.3),
                         Path(roundedRect: CGRect(x: 14.8, y: 9.5, width: 2.6, height: 7.5), cornerRadius: 1.3)]
            )
        case .metricResisted:
            return (
                base: [Path { p in p.move(to: .init(x: 11.3, y: 2.7)); p.addCurve(to: .init(x: 12.7, y: 2.7), control1: .init(x: 11.751, y: 2.531), control2: .init(x: 12.249, y: 2.531)); p.addLine(to: .init(x: 19.3, y: 5.1)); p.addCurve(to: .init(x: 20.5, y: 6.9), control1: .init(x: 20.1, y: 5.4), control2: .init(x: 20.5, y: 6.1)); p.addLine(to: .init(x: 20.5, y: 11.5)); p.addCurve(to: .init(x: 12.6, y: 21.4), control1: .init(x: 20.5, y: 16), control2: .init(x: 17.4, y: 19.8)); p.addCurve(to: .init(x: 11.4, y: 21.4), control1: .init(x: 12.209, y: 21.523), control2: .init(x: 11.791, y: 21.523)); p.addCurve(to: .init(x: 3.5, y: 11.5), control1: .init(x: 6.6, y: 19.8), control2: .init(x: 3.5, y: 16)); p.addLine(to: .init(x: 3.5, y: 6.9)); p.addCurve(to: .init(x: 4.7, y: 5.1), control1: .init(x: 3.5, y: 6.1), control2: .init(x: 3.9, y: 5.4)); p.closeSubpath() }],
                detail: [Path { p in p.move(to: .init(x: 8.4, y: 11.9)); p.addLine(to: .init(x: 10.9, y: 14.4)); p.addLine(to: .init(x: 15.6, y: 9.6)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .metricRecovered:
            return (
                base: [Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))],
                detail: [Path { p in p.move(to: .init(x: 12, y: 7.4)); p.addLine(to: .init(x: 12, y: 12)); p.addLine(to: .init(x: 15.2, y: 14.2)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 11, y: 3.9, width: 2, height: 2)),
                         Path(ellipseIn: CGRect(x: 18.1, y: 11, width: 2, height: 2)),
                         Path(ellipseIn: CGRect(x: 11, y: 18.1, width: 2, height: 2)),
                         Path(ellipseIn: CGRect(x: 3.9, y: 11, width: 2, height: 2))]
            )
        case .actWalk:
            return (
                base: [Path { p in p.move(to: .init(x: 12.6, y: 9.2)); p.addLine(to: .init(x: 10, y: 10.6)); p.addLine(to: .init(x: 8.4, y: 13)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                       Path { p in p.move(to: .init(x: 11.6, y: 14)); p.addLine(to: .init(x: 9.6, y: 17.2)); p.addLine(to: .init(x: 7, y: 19.6)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))],
                detail: [Path(ellipseIn: CGRect(x: 11.9, y: 2.3, width: 4.2, height: 4.2)),
                         Path { p in p.move(to: .init(x: 13.2, y: 8.6)); p.addLine(to: .init(x: 11.6, y: 14)); p.addLine(to: .init(x: 14.4, y: 16.6)); p.addLine(to: .init(x: 15, y: 20.6)) }.strokedPath(.init(lineWidth: 2.6, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 13.2, y: 8.8)); p.addLine(to: .init(x: 15.4, y: 11.4)); p.addLine(to: .init(x: 17.8, y: 12)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .actWater:
            return (
                base: [Path { p in p.move(to: .init(x: 12, y: 2.8)); p.addCurve(to: .init(x: 11, y: 3.3), control1: .init(x: 11.6, y: 2.8), control2: .init(x: 11.2, y: 3)); p.addCurve(to: .init(x: 5.5, y: 14.6), control1: .init(x: 8.6, y: 6.4), control2: .init(x: 5.5, y: 10.6)); p.addCurve(to: .init(x: 12, y: 21.1), control1: .init(x: 5.5, y: 18.19), control2: .init(x: 8.41, y: 21.1)); p.addCurve(to: .init(x: 18.5, y: 14.6), control1: .init(x: 15.59, y: 21.1), control2: .init(x: 18.5, y: 18.19)); p.addCurve(to: .init(x: 13, y: 3.3), control1: .init(x: 18.5, y: 10.6), control2: .init(x: 15.4, y: 6.4)); p.addCurve(to: .init(x: 12, y: 2.8), control1: .init(x: 12.8, y: 3), control2: .init(x: 12.4, y: 2.8)); p.closeSubpath() }],
                detail: [Path { p in p.move(to: .init(x: 12, y: 9.2)); p.addCurve(to: .init(x: 11.5, y: 9.5), control1: .init(x: 11.8, y: 9.2), control2: .init(x: 11.6, y: 9.3)); p.addCurve(to: .init(x: 8.5, y: 15.5), control1: .init(x: 10.2, y: 11.3), control2: .init(x: 8.5, y: 13.5)); p.addCurve(to: .init(x: 12, y: 19), control1: .init(x: 8.5, y: 17.433), control2: .init(x: 10.067, y: 19)); p.addCurve(to: .init(x: 15.5, y: 15.5), control1: .init(x: 13.933, y: 19), control2: .init(x: 15.5, y: 17.433)); p.addCurve(to: .init(x: 12.5, y: 9.5), control1: .init(x: 15.5, y: 13.5), control2: .init(x: 13.8, y: 11.3)); p.addCurve(to: .init(x: 12, y: 9.2), control1: .init(x: 12.4, y: 9.3), control2: .init(x: 12.2, y: 9.2)); p.closeSubpath() }]
            )
        case .actMessage:
            return (
                base: [Path { p in p.move(to: .init(x: 6.7, y: 4)); p.addLine(to: .init(x: 17.3, y: 4)); p.addCurve(to: .init(x: 20.5, y: 7.2), control1: .init(x: 19.067, y: 4), control2: .init(x: 20.5, y: 5.433)); p.addLine(to: .init(x: 20.5, y: 13.8)); p.addCurve(to: .init(x: 17.3, y: 17), control1: .init(x: 20.5, y: 15.567), control2: .init(x: 19.067, y: 17)); p.addLine(to: .init(x: 11.2, y: 17)); p.addLine(to: .init(x: 7.1, y: 20.3)); p.addCurve(to: .init(x: 5.5, y: 19.5), control1: .init(x: 6.4, y: 20.8), control2: .init(x: 5.5, y: 20.3)); p.addLine(to: .init(x: 5.5, y: 16.8)); p.addCurve(to: .init(x: 3.5, y: 13.8), control1: .init(x: 4.28, y: 16.306), control2: .init(x: 3.486, y: 15.116)); p.addLine(to: .init(x: 3.5, y: 7.2)); p.addCurve(to: .init(x: 6.7, y: 4), control1: .init(x: 3.5, y: 5.433), control2: .init(x: 4.933, y: 4)); p.closeSubpath() }],
                detail: [Path(ellipseIn: CGRect(x: 7.05, y: 9.15, width: 2.7, height: 2.7)),
                         Path(ellipseIn: CGRect(x: 10.65, y: 9.15, width: 2.7, height: 2.7)),
                         Path(ellipseIn: CGRect(x: 14.25, y: 9.15, width: 2.7, height: 2.7))]
            )
        case .actBreathe:
            return (
                base: [Path { p in p.move(to: .init(x: 3.6, y: 16.8)); p.addLine(to: .init(x: 9.8, y: 16.8)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))],
                detail: [Path { p in p.move(to: .init(x: 3.6, y: 8.6)); p.addLine(to: .init(x: 13.6, y: 8.6)); p.addCurve(to: .init(x: 16, y: 6.2), control1: .init(x: 14.925, y: 8.6), control2: .init(x: 16, y: 7.525)); p.addCurve(to: .init(x: 13.6, y: 3.8), control1: .init(x: 16, y: 4.875), control2: .init(x: 14.925, y: 3.8)); p.addCurve(to: .init(x: 11.2, y: 6.2), control1: .init(x: 12.275, y: 3.8), control2: .init(x: 11.2, y: 4.875)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 3.6, y: 12.6)); p.addLine(to: .init(x: 17.4, y: 12.6)); p.addCurve(to: .init(x: 19.8, y: 15), control1: .init(x: 18.725, y: 12.6), control2: .init(x: 19.8, y: 13.675)); p.addCurve(to: .init(x: 17.4, y: 17.4), control1: .init(x: 19.8, y: 16.325), control2: .init(x: 18.725, y: 17.4)); p.addCurve(to: .init(x: 15, y: 15), control1: .init(x: 16.075, y: 17.4), control2: .init(x: 15, y: 16.325)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .actShower:
            return (
                base: [Path { p in p.move(to: .init(x: 5.5, y: 11.8)); p.addCurve(to: .init(x: 12, y: 5.3), control1: .init(x: 5.5, y: 8.21), control2: .init(x: 8.41, y: 5.3)); p.addCurve(to: .init(x: 18.5, y: 11.8), control1: .init(x: 15.59, y: 5.3), control2: .init(x: 18.5, y: 8.21)); p.addCurve(to: .init(x: 17.5, y: 12.8), control1: .init(x: 18.5, y: 12.4), control2: .init(x: 18.1, y: 12.8)); p.addLine(to: .init(x: 6.5, y: 12.8)); p.addCurve(to: .init(x: 5.5, y: 11.8), control1: .init(x: 5.9, y: 12.8), control2: .init(x: 5.5, y: 12.4)); p.closeSubpath() }],
                detail: [Path { p in p.move(to: .init(x: 12, y: 3.4)); p.addLine(to: .init(x: 12, y: 5.6)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 6.6, y: 12.4)); p.addLine(to: .init(x: 17.4, y: 12.4)) }.strokedPath(.init(lineWidth: 2.2, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 7.15, y: 15.15, width: 2.5, height: 2.5)),
                         Path(ellipseIn: CGRect(x: 10.75, y: 15.15, width: 2.5, height: 2.5)),
                         Path(ellipseIn: CGRect(x: 14.35, y: 15.15, width: 2.5, height: 2.5)),
                         Path(ellipseIn: CGRect(x: 8.95, y: 18.55, width: 2.5, height: 2.5)),
                         Path(ellipseIn: CGRect(x: 12.55, y: 18.55, width: 2.5, height: 2.5))]
            )
        case .actRead:
            return (
                base: [Path(roundedRect: CGRect(x: 3, y: 9, width: 18, height: 11.4), cornerRadius: 3.2)],
                detail: [Path { p in p.move(to: .init(x: 4.8, y: 5.1)); p.addCurve(to: .init(x: 11, y: 7.1), control1: .init(x: 7.2, y: 5.3), control2: .init(x: 9.4, y: 6)); p.addLine(to: .init(x: 11, y: 18.3)); p.addCurve(to: .init(x: 4.8, y: 16.5), control1: .init(x: 9.3, y: 17.3), control2: .init(x: 7.1, y: 16.7)); p.addCurve(to: .init(x: 4, y: 15.6), control1: .init(x: 4.3, y: 16.5), control2: .init(x: 4, y: 16.1)); p.addLine(to: .init(x: 4, y: 6)); p.addCurve(to: .init(x: 4.8, y: 5.1), control1: .init(x: 4, y: 5.5), control2: .init(x: 4.3, y: 5.1)); p.closeSubpath() },
                         Path { p in p.move(to: .init(x: 19.2, y: 5.1)); p.addCurve(to: .init(x: 13, y: 7.1), control1: .init(x: 16.8, y: 5.3), control2: .init(x: 14.6, y: 6)); p.addLine(to: .init(x: 13, y: 18.3)); p.addCurve(to: .init(x: 19.2, y: 16.5), control1: .init(x: 14.7, y: 17.3), control2: .init(x: 16.9, y: 16.7)); p.addCurve(to: .init(x: 20, y: 15.6), control1: .init(x: 19.7, y: 16.5), control2: .init(x: 20, y: 16.1)); p.addLine(to: .init(x: 20, y: 6)); p.addCurve(to: .init(x: 19.2, y: 5.1), control1: .init(x: 20, y: 5.5), control2: .init(x: 19.7, y: 5.1)); p.closeSubpath() }]
            )
        case .close:
            return (
                base: [Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))],
                detail: [Path { p in p.move(to: .init(x: 8.6, y: 8.6)); p.addLine(to: .init(x: 15.4, y: 15.4)); p.move(to: .init(x: 15.4, y: 8.6)); p.addLine(to: .init(x: 8.6, y: 15.4)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .x:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 7, y: 7)); p.addLine(to: .init(x: 17, y: 17)); p.move(to: .init(x: 17, y: 7)); p.addLine(to: .init(x: 7, y: 17)) }.strokedPath(.init(lineWidth: 2.6, lineCap: .round, lineJoin: .round))]
            )
        case .check:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 5.6, y: 12.6)); p.addLine(to: .init(x: 9.7, y: 16.7)); p.addLine(to: .init(x: 18.4, y: 7.8)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .checkCircle:
            return (
                base: [Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))],
                detail: [Path { p in p.move(to: .init(x: 8.2, y: 12.2)); p.addLine(to: .init(x: 10.8, y: 14.8)); p.addLine(to: .init(x: 15.8, y: 9.6)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .chevronDown:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 7, y: 9.5)); p.addLine(to: .init(x: 12, y: 14.5)); p.addLine(to: .init(x: 17, y: 9.5)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .chevronUp:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 7, y: 14.5)); p.addLine(to: .init(x: 12, y: 9.5)); p.addLine(to: .init(x: 17, y: 14.5)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .chevronLeft:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 14.5, y: 7)); p.addLine(to: .init(x: 9.5, y: 12)); p.addLine(to: .init(x: 14.5, y: 17)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .chevronRight:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 9.5, y: 7)); p.addLine(to: .init(x: 14.5, y: 12)); p.addLine(to: .init(x: 9.5, y: 17)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .chevronUpDown:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 8, y: 9.5)); p.addLine(to: .init(x: 12, y: 5.5)); p.addLine(to: .init(x: 16, y: 9.5)); p.move(to: .init(x: 8, y: 14.5)); p.addLine(to: .init(x: 12, y: 18.5)); p.addLine(to: .init(x: 16, y: 14.5)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .plus:
            return (
                base: [],
                detail: [Path { p in p.move(to: .init(x: 12, y: 5.5)); p.addLine(to: .init(x: 12, y: 18.5)); p.move(to: .init(x: 5.5, y: 12)); p.addLine(to: .init(x: 18.5, y: 12)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .search:
            return (
                base: [Path(ellipseIn: CGRect(x: 5.5, y: 5.5, width: 10, height: 10))],
                detail: [Path { p in p.move(to: .init(x: 10.5, y: 4.4)); p.addCurve(to: .init(x: 5.217, y: 7.45), control1: .init(x: 8.321, y: 4.4), control2: .init(x: 6.307, y: 5.563)); p.addCurve(to: .init(x: 5.217, y: 13.55), control1: .init(x: 4.128, y: 9.337), control2: .init(x: 4.128, y: 11.663)); p.addCurve(to: .init(x: 10.5, y: 16.6), control1: .init(x: 6.307, y: 15.437), control2: .init(x: 8.321, y: 16.6)); p.addCurve(to: .init(x: 16.6, y: 10.5), control1: .init(x: 13.869, y: 16.6), control2: .init(x: 16.6, y: 13.869)); p.addCurve(to: .init(x: 10.5, y: 4.4), control1: .init(x: 16.6, y: 7.131), control2: .init(x: 13.869, y: 4.4)); p.closeSubpath() }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 15.4, y: 15.4)); p.addLine(to: .init(x: 19.8, y: 19.8)) }.strokedPath(.init(lineWidth: 2.6, lineCap: .round, lineJoin: .round))]
            )
        case .trash:
            return (
                base: [Path(roundedRect: CGRect(x: 6, y: 8, width: 12, height: 12.6), cornerRadius: 2.8)],
                detail: [Path { p in p.move(to: .init(x: 4.6, y: 6.6)); p.addLine(to: .init(x: 19.4, y: 6.6)) }.strokedPath(.init(lineWidth: 2.2, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 9.6, y: 6.4)); p.addLine(to: .init(x: 9.6, y: 5)); p.addCurve(to: .init(x: 10.7, y: 3.9), control1: .init(x: 9.6, y: 4.392), control2: .init(x: 10.092, y: 3.9)); p.addLine(to: .init(x: 13.3, y: 3.9)); p.addCurve(to: .init(x: 14.4, y: 5), control1: .init(x: 13.908, y: 3.9), control2: .init(x: 14.4, y: 4.392)); p.addLine(to: .init(x: 14.4, y: 6.4)) }.strokedPath(.init(lineWidth: 1.9, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 10.2, y: 11.2)); p.addLine(to: .init(x: 10.2, y: 16.8)); p.move(to: .init(x: 13.8, y: 11.2)); p.addLine(to: .init(x: 13.8, y: 16.8)) }.strokedPath(.init(lineWidth: 2, lineCap: .round, lineJoin: .round))]
            )
        case .lockOpen:
            return (
                base: [Path(roundedRect: CGRect(x: 4, y: 10, width: 16, height: 11.5), cornerRadius: 3.2)],
                detail: [Path { p in p.move(to: .init(x: 8, y: 10.6)); p.addLine(to: .init(x: 8, y: 8)); p.addCurve(to: .init(x: 11.185, y: 4.001), control1: .init(x: 7.96, y: 6.074), control2: .init(x: 9.299, y: 4.393)); p.addCurve(to: .init(x: 15.7, y: 6.4), control1: .init(x: 13.071, y: 3.61), control2: .init(x: 14.969, y: 4.618)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 10.2, y: 13, width: 3.6, height: 3.6)),
                         Path(roundedRect: CGRect(x: 11.05, y: 15, width: 1.9, height: 3.4), cornerRadius: 0.95)]
            )
        case .minusCircle:
            return (
                base: [Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))],
                detail: [Path { p in p.move(to: .init(x: 8, y: 12)); p.addLine(to: .init(x: 16, y: 12)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .exclamationCircle:
            return (
                base: [Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))],
                detail: [Path { p in p.move(to: .init(x: 12, y: 7.4)); p.addLine(to: .init(x: 12, y: 12.8)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 10.55, y: 14.95, width: 2.9, height: 2.9))]
            )
        case .exclamationTriangle:
            return (
                base: [Path { p in p.move(to: .init(x: 10.3, y: 4.1)); p.addCurve(to: .init(x: 13.7, y: 4.1), control1: .init(x: 11.1, y: 2.8), control2: .init(x: 12.9, y: 2.8)); p.addLine(to: .init(x: 20.7, y: 16.2)); p.addCurve(to: .init(x: 19, y: 19.2), control1: .init(x: 21.5, y: 17.5), control2: .init(x: 20.5, y: 19.2)); p.addLine(to: .init(x: 5, y: 19.2)); p.addCurve(to: .init(x: 3.3, y: 16.2), control1: .init(x: 3.5, y: 19.2), control2: .init(x: 2.5, y: 17.5)); p.closeSubpath() }],
                detail: [Path { p in p.move(to: .init(x: 12, y: 8.8)); p.addLine(to: .init(x: 12, y: 13)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 10.65, y: 14.75, width: 2.7, height: 2.7))]
            )
        case .globe:
            return (
                base: [Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))],
                detail: [Path { p in p.move(to: .init(x: 12, y: 4)); p.addCurve(to: .init(x: 8.8, y: 12), control1: .init(x: 9.9, y: 6.2), control2: .init(x: 8.8, y: 8.9)); p.addCurve(to: .init(x: 12, y: 20), control1: .init(x: 8.8, y: 15.1), control2: .init(x: 9.9, y: 17.8)); p.addCurve(to: .init(x: 15.2, y: 12), control1: .init(x: 14.1, y: 17.8), control2: .init(x: 15.2, y: 15.1)); p.addCurve(to: .init(x: 12, y: 4), control1: .init(x: 15.2, y: 8.9), control2: .init(x: 14.1, y: 6.2)); p.closeSubpath() }.strokedPath(.init(lineWidth: 2, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 4.6, y: 12)); p.addLine(to: .init(x: 19.4, y: 12)) }.strokedPath(.init(lineWidth: 2, lineCap: .round, lineJoin: .round))]
            )
        case .eyeSlash:
            return (
                base: [Path { p in p.move(to: .init(x: 12, y: 5.5)); p.addCurve(to: .init(x: 20.6, y: 11.1), control1: .init(x: 16.3, y: 5.5), control2: .init(x: 19.5, y: 8.5)); p.addCurve(to: .init(x: 20.6, y: 12.9), control1: .init(x: 20.8, y: 11.7), control2: .init(x: 20.8, y: 12.3)); p.addCurve(to: .init(x: 12, y: 18.5), control1: .init(x: 19.5, y: 15.5), control2: .init(x: 16.3, y: 18.5)); p.addCurve(to: .init(x: 3.4, y: 12.9), control1: .init(x: 7.7, y: 18.5), control2: .init(x: 4.5, y: 15.5)); p.addCurve(to: .init(x: 3.4, y: 11.1), control1: .init(x: 3.2, y: 12.3), control2: .init(x: 3.2, y: 11.7)); p.addCurve(to: .init(x: 12, y: 5.5), control1: .init(x: 4.5, y: 8.5), control2: .init(x: 7.7, y: 5.5)); p.closeSubpath() }],
                detail: [Path(ellipseIn: CGRect(x: 9, y: 9, width: 6, height: 6)),
                         Path { p in p.move(to: .init(x: 4.6, y: 4.6)); p.addLine(to: .init(x: 19.4, y: 19.4)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .lightbulb:
            return (
                base: [Path { p in p.move(to: .init(x: 12, y: 2.8)); p.addCurve(to: .init(x: 5.605, y: 7.397), control1: .init(x: 9.098, y: 2.785), control2: .init(x: 6.516, y: 4.641)); p.addCurve(to: .init(x: 8, y: 14.9), control1: .init(x: 4.694, y: 10.153), control2: .init(x: 5.661, y: 13.182)); p.addCurve(to: .init(x: 9, y: 16.9), control1: .init(x: 8.6, y: 15.4), control2: .init(x: 9, y: 16.1)); p.addLine(to: .init(x: 9, y: 17)); p.addLine(to: .init(x: 15, y: 17)); p.addLine(to: .init(x: 15, y: 16.9)); p.addCurve(to: .init(x: 16, y: 14.9), control1: .init(x: 15, y: 16.1), control2: .init(x: 15.4, y: 15.4)); p.addCurve(to: .init(x: 18.395, y: 7.397), control1: .init(x: 18.339, y: 13.182), control2: .init(x: 19.306, y: 10.153)); p.addCurve(to: .init(x: 12, y: 2.8), control1: .init(x: 17.484, y: 4.641), control2: .init(x: 14.902, y: 2.785)); p.closeSubpath() }],
                detail: [Path(ellipseIn: CGRect(x: 9.4, y: 7, width: 5.2, height: 5.2)),
                         Path { p in p.move(to: .init(x: 9.3, y: 18.6)); p.addLine(to: .init(x: 14.7, y: 18.6)) }.strokedPath(.init(lineWidth: 2.1, lineCap: .round, lineJoin: .round)),
                         Path { p in p.move(to: .init(x: 10.6, y: 20.8)); p.addLine(to: .init(x: 13.4, y: 20.8)) }.strokedPath(.init(lineWidth: 1.9, lineCap: .round, lineJoin: .round))]
            )
        case .quote:
            return (
                base: [],
                detail: [Path(ellipseIn: CGRect(x: 4.6, y: 11, width: 6, height: 6)),
                         Path { p in p.move(to: .init(x: 4.9, y: 13.6)); p.addCurve(to: .init(x: 8.9, y: 6.8), control1: .init(x: 4.9, y: 10.6), control2: .init(x: 6.3, y: 8.2)) }.strokedPath(.init(lineWidth: 2.2, lineCap: .round, lineJoin: .round)),
                         Path(ellipseIn: CGRect(x: 13.1, y: 11, width: 6, height: 6)),
                         Path { p in p.move(to: .init(x: 13.4, y: 13.6)); p.addCurve(to: .init(x: 17.4, y: 6.8), control1: .init(x: 13.4, y: 10.6), control2: .init(x: 14.8, y: 8.2)) }.strokedPath(.init(lineWidth: 2.2, lineCap: .round, lineJoin: .round))]
            )
        case .leaf:
            return (
                base: [Path { p in p.move(to: .init(x: 20, y: 4)); p.addCurve(to: .init(x: 5, y: 15), control1: .init(x: 11.5, y: 4), control2: .init(x: 5, y: 7.8)); p.addCurve(to: .init(x: 6.3, y: 19.4), control1: .init(x: 5, y: 16.7), control2: .init(x: 5.5, y: 18.2)); p.addCurve(to: .init(x: 11, y: 21), control1: .init(x: 7.6, y: 20.4), control2: .init(x: 9.2, y: 21)); p.addCurve(to: .init(x: 20, y: 4), control1: .init(x: 18, y: 21), control2: .init(x: 20, y: 13.5)); p.closeSubpath() }],
                detail: [Path { p in p.move(to: .init(x: 4.6, y: 20.4)); p.addCurve(to: .init(x: 16, y: 8.5), control1: .init(x: 8, y: 15), control2: .init(x: 11.5, y: 11.5)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        case .cardText:
            return (
                base: [Path(roundedRect: CGRect(x: 3, y: 4.5, width: 18, height: 15), cornerRadius: 3.2)],
                detail: [Path { p in p.move(to: .init(x: 7, y: 9.5)); p.addLine(to: .init(x: 17, y: 9.5)); p.move(to: .init(x: 7, y: 13.5)); p.addLine(to: .init(x: 13, y: 13.5)) }.strokedPath(.init(lineWidth: 2.4, lineCap: .round, lineJoin: .round))]
            )
        }
    }
}
