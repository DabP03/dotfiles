import QtQuick
import Quickshell.Services.Pam

// PAM authentication state machine for the lockscreen.
//
// One instance per WlSessionLock (see LockScreen.qml), shared by every
// screen's surface: typing on any monitor feeds the same session.
//
// Flow (the official quickshell-examples pattern): the surface hands the
// typed password to submit(), which starts a fresh PAM session; pam_unix
// asks for it and onPamMessage answers immediately. Responding from
// submit() instead would race the user's Enter against responseRequired,
// which is only true once PAM actually asks — the conversation is async.
//
// States:
//   prompt   waiting for a password
//   checking PAM is running (surface shows the spinner)
//   error    last attempt failed; `message` holds the reason
//   success  authenticated; LockScreen unlocks on `unlocked`
QtObject {
    id: root

    signal unlocked()

    property string state: "prompt"
    property string message: ""

    // Password captured on submit; fed to PAM the moment it asks.
    property string pendingPassword: ""

    // config names a file in /etc/pam.d — ship pam/quickshell-lock there.
    readonly property PamContext pam: PamContext {
        id: pam
        config: "quickshell-lock"

        // Emitted after the responseRequired change signal, so the guard
        // below sees the fresh value.
        onPamMessage: {
            if (pam.responseRequired && root.pendingPassword !== "") {
                const pw = root.pendingPassword;
                root.pendingPassword = "";
                pam.respond(pw);
            }
        }

        onCompleted: (result) => {
            root.pendingPassword = "";
            if (result === PamResult.Success) {
                root.state = "success";
                root.unlocked();
            } else {
                root.state = "error";
                if (result === PamResult.Failed)
                    root.message = "wrong password";
                else if (result === PamResult.MaxTries)
                    root.message = "too many attempts";
                else
                    root.message = "authentication failed";
            }
        }

        // An error event is always followed by completed(PamResult.Error),
        // which owns the message; this only lands the state.
        onError: root.state = "error"
    }

    // Called when the user starts typing again after a failure: back to
    // prompt; the next submit() starts a fresh session.
    function clearError(): void {
        if (root.state === "error") {
            root.state = "prompt";
            root.message = "";
        }
    }

    function submit(password: string): void {
        if (password === "" || pam.active)
            return;
        root.pendingPassword = password;
        root.state = "checking";
        pam.start();
    }

    function reset(): void {
        pam.abort();
        root.pendingPassword = "";
        root.state = "prompt";
        root.message = "";
    }
}