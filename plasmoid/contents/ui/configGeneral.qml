import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_textWidth: textWidth.value
    property alias cfg_spriteScale: spriteScale.value
    property alias cfg_fontSize: fontSize.value
    property alias cfg_showDetail: showDetail.checked
    property alias cfg_doneSeconds: doneSeconds.value

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: textWidth
            Kirigami.FormData.label: "Text width (px, 0 = fit text):"
            from: 0; to: 1000; stepSize: 10
        }
        QQC2.SpinBox {
            id: spriteScale
            Kirigami.FormData.label: "Crab size (% of panel height):"
            from: 30; to: 100; stepSize: 5
        }
        QQC2.SpinBox {
            id: fontSize
            Kirigami.FormData.label: "Font size (pt, 0 = theme default):"
            from: 0; to: 32
        }
        QQC2.CheckBox {
            id: showDetail
            Kirigami.FormData.label: "Show what it's doing:"
            text: "e.g. “· Editing main.py”"
        }
        QQC2.SpinBox {
            id: doneSeconds
            Kirigami.FormData.label: "Show “Done ✓” for (seconds):"
            from: 5; to: 3600; stepSize: 5
        }
    }
}
