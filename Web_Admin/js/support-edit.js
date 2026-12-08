const supportEmail = document.getElementById("support-email");
const supportContact = document.getElementById("support-contact");
const supportLocation = document.getElementById("support-location");

const editBtn = document.getElementById("support-edit");
const saveBtn = document.getElementById("support-save");
const cancelBtn = document.getElementById("support-cancel");

let originalInfo = {};

/* Update the "OCPS contact information" panel on the Dashboard page */
function applySupportInfo(info) {
    const e = document.getElementById("info-email");
    const p = document.getElementById("info-phone");
    const a = document.getElementById("info-address");

    if (e) e.textContent = info.email;
    if (p) p.textContent = info.contact;
    if (a) a.textContent = info.location;
}

/* Load previously saved info (if any) */
(function loadSupportInfo() {
    try {
        const saved = JSON.parse(localStorage.getItem("hug-support-info") || "null");
        if (!saved) return;

        supportEmail.value = saved.email;
        supportContact.value = saved.contact;
        supportLocation.value = saved.location;
        applySupportInfo(saved);
    } catch (e) {}
})();

editBtn.addEventListener("click", function () {

    originalInfo = {
        email: supportEmail.value,
        contact: supportContact.value,
        location: supportLocation.value
    };

    supportEmail.readOnly = false;
    supportContact.readOnly = false;
    supportLocation.readOnly = false;

    editBtn.hidden = true;
    saveBtn.hidden = false;
    cancelBtn.hidden = false;
});

cancelBtn.addEventListener("click", function () {

    supportEmail.value = originalInfo.email;
    supportContact.value = originalInfo.contact;
    supportLocation.value = originalInfo.location;

    supportEmail.readOnly = true;
    supportContact.readOnly = true;
    supportLocation.readOnly = true;

    editBtn.hidden = false;
    saveBtn.hidden = true;
    cancelBtn.hidden = true;

    const msg = document.getElementById("support-message");
    if (msg) {
        msg.textContent = "";
        msg.className = "form-message";
    }
});
