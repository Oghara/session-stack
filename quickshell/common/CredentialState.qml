import QtQml

QtObject {
    enum Method {
        Password = 0,
        Face = 1,
        Fingerprint = 2
    }

    property string text: ""
    property int method: CredentialState.Password

    function clear() {
        text = "";
    }
}
