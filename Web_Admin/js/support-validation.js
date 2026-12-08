function validateSupportInfo(email, contact, location) {

    const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    if (!email || !contact || !location) {
        return "Please fill in all fields.";
    }

    if (!emailPattern.test(email)) {
        return "Please enter a valid email address.";
    }

    const contactPattern = /^[0-9+\-()\sA-Za-z.,]+$/;
    const digitCount = contact.replace(/\D/g, "").length;

    if (!contactPattern.test(contact) || digitCount < 7) {
        return "Please enter a valid contact number.";
    }

    if (location.length < 10) {
        return "Please enter a complete office location.";
    }

    return "";
}
