const supportForm = document.getElementById("support-form");
const supportMessage = document.getElementById("support-message");

supportForm.addEventListener("submit", function (event) {

    event.preventDefault();

    const email = supportEmail.value.trim();
    const contact = supportContact.value.trim();
    const location = supportLocation.value.trim();

    const error = validateSupportInfo(email, contact, location);

    if (error) {
        supportMessage.textContent = error;
        supportMessage.className = "form-message error";
        return;
    }

    const updatedInfo = {
        email: email,
        contact: contact,
        location: location
    };

    try {
        localStorage.setItem("hug-support-info", JSON.stringify(updatedInfo));
    } catch (e) {}

    applySupportInfo(updatedInfo);

    supportEmail.readOnly = true;
    supportContact.readOnly = true;
    supportLocation.readOnly = true;

    editBtn.hidden = false;
    saveBtn.hidden = true;
    cancelBtn.hidden = true;

    supportMessage.textContent = "Support information successfully updated!";
    supportMessage.className = "form-message success";
});
