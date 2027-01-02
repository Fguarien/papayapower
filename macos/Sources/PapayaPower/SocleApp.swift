import PapayaCore
import SwiftUI

/// What the shared file Socle.swift needs to know about PapayaPower.
enum SocleApp {
    static let name = "PapayaPower"
    static let repository = URL(string: "https://github.com/Fguarien/papayapower")!
    static let menuBarKey = Pref.menuBarEnabled
    static let dockKey = Pref.dockIconEnabled
    static var tagline: String { tr("La santé des batteries autour de vous : Mac, iPhone, iPad, accessoires et onduleurs.") }

    static let help = [
        HelpTopic(title: "Premiers pas", symbol: "sparkles", entries: [
            ("Rien à régler", "Les relevés commencent tout de suite. Les Réglages servent au réseau, aux notifications et à la supervision."),
            ("Panneau de la barre des menus", "Un clic sur l'icône montre l'essentiel : charge, santé, temps restant, cycles, température."),
            ("Fenêtre PapayaPower", "La double flèche du panneau l'ouvre. Onglets : Ce Mac, Historique, iPhone/iPad et, s'il y a lieu, Réseau."),
            ("Fenêtre Détails", "« Plus de détails… » l'ouvre à la place de la fenêtre PapayaPower. Une seule des deux à la fois."),
        ]),
        HelpTopic(title: "Ce que disent les chiffres", symbol: "percent", entries: [
            ("Le chargeur charge-t-il vraiment ?", "Le bandeau du haut répond, sur la moyenne des cinq dernières minutes. « Branché, mais la batterie se vide » : le chargeur est reconnu, mais le Mac consomme plus qu'il n'apporte, ou la charge se coupe sans cesse. Essayez un autre câble, un autre chargeur, ou fermez ce qui fait travailler le Mac. Une batterie usée peut aussi en être la cause."),
            ("Charge", "Charge actuelle, par rapport à ce que la batterie peut contenir aujourd'hui."),
            ("Santé", "Capacité à pleine charge divisée par la capacité d'origine. 100 % : comme neuve. Sous 80 %, Apple la considère comme usée."),
            ("Cycles", "Un cycle : 100 % de la capacité utilisée, en une ou plusieurs fois. Une batterie de Mac est prévue pour 1000 cycles, 300 à 500 sur les anciens modèles."),
            ("Température", "Celle de la batterie. Au-dessus de 35 °C, elle s'use plus vite."),
            ("Santé peu fiable", "La jauge est déréglée si elle annonce plus de charge que la pleine capacité. Chargez à 100 %, puis laissez le Mac s'éteindre seul, une fois."),
        ]),
        HelpTopic(title: "iPhone et iPad", symbol: "iphone", entries: [
            ("Première fois", "Branchez l'appareil en USB et touchez « Se fier ». Il est ensuite vu en Wi-Fi si sa synchro Wi-Fi est active dans le Finder."),
            ("Chercher maintenant", "⌘⇧R. L'intervalle se choisit dans Réglages, Relevés."),
            ("Santé absente", "Les versions récentes d'iOS ne répondent plus à toutes les questions. La santé peut manquer alors que la charge est là."),
        ]),
        HelpTopic(title: "Historique", symbol: "clock", entries: [
            ("Enregistrement", "Seul, une fois par jour par défaut, ou tout de suite avec ⌘S."),
            ("Exporter ou supprimer", "Fenêtre Détails, Historique : export en CSV, suppression des lignes choisies ou de tout l'appareil."),
        ]),
        HelpTopic(title: "Plusieurs ordinateurs", symbol: "network", entries: [
            ("Membre et maître", "Un membre ne voit que ses relevés et les partage. Le maître voit tous les membres et garde leurs relevés."),
            ("Clé réseau", "La même partout : un membre ne répond alors qu'à un maître qui la connaît. Elle peut aussi être dans /Users/Shared/PapayaPower/network.key."),
            ("Le maître ne voit pas un membre", "Vérifiez que la clé est la même des deux côtés et que PapayaPower tourne chez le membre."),
        ]),
        HelpTopic(title: "Onduleurs", symbol: "powerplug", entries: [
            ("En USB", "macOS le trouve seul. La section n'apparaît que s'il y en a un."),
            ("Serveur NUT", "Ajoutez son adresse dans Réglages, Onduleurs. Lecture seule, sans identifiant."),
        ]),
        HelpTopic(title: "Notifications et supervision", symbol: "bell", entries: [
            ("Alertes", "Chaque alerte part une fois au passage du seuil, puis se réarme quand le niveau remonte."),
            ("Prometheus", "Réglages, Supervision : adresse du Pushgateway, utilisateur, mot de passe, intervalle. Un maître publie aussi ses membres."),
        ]),
        HelpTopic(title: "Rapports et ligne de commande", symbol: "printer", entries: [
            ("Imprimer", "⌘P imprime le rapport de ce Mac. Les modèles HTML se changent dans Réglages, Impression."),
            ("Commande papaya", "/Applications/PapayaPower.app/Contents/Helpers/papaya affiche un résumé. Options : --json, --raw, --metrics, --ios, --nut, --peers."),
        ]),
        HelpTopic(title: "Réglages", symbol: "gearshape", entries: [
            ("Général", "Ouverture avec la session. Thème clair, sombre ou comme le système ; icône dans la barre des menus, dans le Dock, ou les deux."),
            ("Langue", "Français, anglais, néerlandais, allemand, espagnol, ou la langue du système. Elle change au prochain lancement."),
            ("Fermer la fenêtre", "Avec l'icône dans la barre des menus, PapayaPower continue. Avec le Dock seul, fermer la dernière fenêtre quitte PapayaPower."),
            ("Raccourcis", "⌘R actualiser, ⌘S enregistrer, ⌘P imprimer, ⌘, réglages, ⌘? cette aide."),
        ]),
        HelpTopic(title: "Confidentialité", symbol: "hand.raised", entries: [
            ("Sur ce Mac", "Les relevés et l'historique restent sur ce Mac. Le mot de passe du Pushgateway est dans le Trousseau."),
            ("Sur le réseau local", "Si le partage est actif, un maître peut lire les relevés de ce Mac : noms et numéros de série compris. Décochez le partage dans Réglages, Relevés pour l'arrêter."),
            ("Vers le Pushgateway", "Rien ne part tant que la publication n'est pas activée dans Réglages, Supervision."),
        ]),
        HelpTopic(title: "En cas de problème", symbol: "lifepreserver", entries: [
            ("« Développeur non identifié »", "Réglages Système, Confidentialité et sécurité, « Ouvrir quand même ». Une fois suffit."),
            ("Un pare-feu demande", "Autorisez PapayaPower : il a besoin du réseau local pour trouver les membres."),
            ("Aucune batterie affichée", "Un Mac de bureau n'en a pas. Branchez un iPhone ou un onduleur, ou faites-en le maître."),
            ("Journal", "Réglages, À propos, « Exporter le journal… ». Il ne contient ni nom d'app, ni adresse, ni jeton."),
            ("Nous écrire", "Réglages, À propos : adresse de contact et lien vers le code. Joignez le journal."),
        ]),
    ]
}

struct HelpButton: View {
    var body: some View {
        Button { HelpWindow.shared.show() } label: { Image(systemName: "questionmark.circle").font(.system(size: 14)) }
            .buttonStyle(.borderless)
            .help(tr("Aide \(SocleApp.name)"))
    }
}

/// PapayaCore names parts and types in English (command line, JSON, Linux): translated here.
extension PeripheralSnapshot {
    static func title(part: String) -> String {
        switch part {
        case "": return tr("Batterie")
        case "left": return tr("Gauche")
        case "right": return tr("Droite")
        case "case": return tr("Boîtier")
        default: return part
        }
    }

    var localizedSummary: String {
        if parts.isEmpty { return tr("niveau non communiqué") }
        return parts.map { ($0.label.isEmpty ? "" : Self.title(part: $0.label) + " ") + Format.percent($0.value, digits: 0) }.joined(separator: " · ")
    }

    var localizedType: String {
        switch type {
        case "keyboard": return tr("Clavier")
        case "mouse": return tr("Souris")
        case "trackpad": return tr("Trackpad")
        case "headphones": return tr("Écouteurs")
        case "headset": return tr("Casque")
        case "gamepad": return tr("Manette")
        default: return tr("Autre")
        }
    }
}
