import QtQml

QtObject {
    enum Method {
        Password = 0,
        Face = 1,
        Fingerprint = 2
    }

    property string text: ""
    property int method: CredentialState.Password

    function availableMethods(password, face, fingerprint) {
        const methods = [];
        if (password)
            methods.push(CredentialState.Password);
        if (face)
            methods.push(CredentialState.Face);
        if (fingerprint)
            methods.push(CredentialState.Fingerprint);
        return methods;
    }

    function clear() {
        text = "";
    }
}
