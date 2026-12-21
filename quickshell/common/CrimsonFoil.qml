pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "CrimsonTheme.js" as Theme

// Holographic foil for the deck label and the stickers.
Shape {
    id: foil

    required property string path
    required property real start
    required property real end

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: "transparent"
        fillGradient: LinearGradient {
            x1: foil.start
            x2: foil.end
            y1: 0
            y2: 30
            GradientStop {
                position: 0
                color: Theme.daemonColors[0]
            }
            GradientStop {
                position: 0.27
                color: "#e5ffff"
            }
            GradientStop {
                position: 0.48
                color: Theme.daemonColors[1]
            }
            GradientStop {
                position: 0.72
                color: Theme.daemonColors[2]
            }
            GradientStop {
                position: 1
                color: "#fff2a1"
            }
        }
        PathSvg {
            path: foil.path
        }
    }
}
