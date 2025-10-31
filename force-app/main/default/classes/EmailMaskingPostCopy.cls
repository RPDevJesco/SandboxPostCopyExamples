public class EmailMaskingPostCopy implements SandboxPostCopy {

    private static final Set<String> ALLOWED_EMAILS = new Set<String>{
            'admin@example.com',
            'testuser@example.com'
    };

    public void runApexClass(SandboxContext context) {
        System.debug('Starting EmailMaskingPostCopy for sandbox: ' + context.sandboxName());

        try {
            Set<String> allowedEmails = getAllowedEmailsFromMetadata();
            allowedEmails.addAll(ALLOWED_EMAILS);

            // Try to mask users, but don't fail if it errors
            try {
                maskUserEmails(allowedEmails, context.sandboxName());
            } catch (Exception userEx) {
                System.debug('Error masking user emails: ' + userEx.getMessage());
                // Continue with other objects even if users fail
            }

            // Mask Contact emails
            maskContactEmails(allowedEmails, context.sandboxName());

            // Mask Lead emails
            maskLeadEmails(allowedEmails, context.sandboxName());

            System.debug('EmailMaskingPostCopy completed successfully');

        } catch (Exception e) {
            System.debug('Error in EmailMaskingPostCopy: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
        }
    }

    private Set<String> getAllowedEmailsFromMetadata() {
        Set<String> allowedEmails = new Set<String>();

        // Query your custom metadata type
        /*
        for (Allowed_Email__mdt allowedEmail : [
                SELECT Email__c
                FROM Allowed_Email__mdt
                WHERE IsActive__c = true
        ]) {
            if (String.isNotBlank(allowedEmail.Email__c)) {
                allowedEmails.add(allowedEmail.Email__c.toLowerCase());
            }
        }
        */
        return allowedEmails;
    }

    private void maskUserEmails(Set<String> allowedEmails, String sandboxName) {
        List<User> usersToUpdate = new List<User>();

        for (User u : [
                SELECT Id, Email, Username
                FROM User
                WHERE IsActive = true
        ]) {
            if (!allowedEmails.contains(u.Email.toLowerCase())) {
                u.Email = maskEmail(u.Email, sandboxName);
                usersToUpdate.add(u);
            }
        }

        if (!usersToUpdate.isEmpty()) {
            // Use Database.update with allOrNone = false to handle partial failures
            Database.SaveResult[] results = Database.update(usersToUpdate, false);

            Integer successCount = 0;
            for (Database.SaveResult result : results) {
                if (result.isSuccess()) {
                    successCount++;
                } else {
                    System.debug('Failed to update user: ' + result.getErrors());
                }
            }
            System.debug('Masked ' + successCount + ' of ' + usersToUpdate.size() + ' user emails');
        }
    }

    private void maskContactEmails(Set<String> allowedEmails, String sandboxName) {
        List<Contact> contactsToUpdate = new List<Contact>();

        for (Contact c : [
                SELECT Id, Email
                FROM Contact
                WHERE Email != null
                LIMIT 10000
        ]) {
            if (!allowedEmails.contains(c.Email.toLowerCase())) {
                c.Email = maskEmail(c.Email, sandboxName);
                contactsToUpdate.add(c);
            }
        }

        if (!contactsToUpdate.isEmpty()) {
            update contactsToUpdate;
            System.debug('Masked ' + contactsToUpdate.size() + ' contact emails');
        }
    }

    private void maskLeadEmails(Set<String> allowedEmails, String sandboxName) {
        List<Lead> leadsToUpdate = new List<Lead>();

        for (Lead l : [
                SELECT Id, Email
                FROM Lead
                WHERE Email != null
                AND IsConverted = false
                LIMIT 10000
        ]) {
            if (!allowedEmails.contains(l.Email.toLowerCase())) {
                l.Email = maskEmail(l.Email, sandboxName);
                leadsToUpdate.add(l);
            }
        }

        if (!leadsToUpdate.isEmpty()) {
            update leadsToUpdate;
            System.debug('Masked ' + leadsToUpdate.size() + ' lead emails');
        }
    }

    private String maskEmail(String originalEmail, String sandboxName) {
        String localPart = originalEmail.substringBefore('@');
        return localPart + '.' + sandboxName + '@example.com.invalid';
    }
}