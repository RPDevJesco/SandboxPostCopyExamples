@isTest
public class EmailMaskingPostCopyTest {

    @TestSetup
    static void setupTestData() {
        // Create test contacts for testEmailMasking only
        List<Contact> contacts = new List<Contact>();

        Contact allowedContact = new Contact(
                FirstName = 'Allowed',
                LastName = 'Contact',
                Email = 'testuser@example.com'  // This is in hard-coded allowed list
        );
        contacts.add(allowedContact);

        Contact maskedContact = new Contact(
                FirstName = 'Masked',
                LastName = 'Contact',
                Email = 'customer@realcompany.com'
        );
        contacts.add(maskedContact);

        insert contacts;
    }

    @isTest
    static void testEmailMasking() {
        // Get test contacts
        Contact allowedContact = [SELECT Id, Email FROM Contact WHERE Email = 'testuser@example.com' LIMIT 1];
        Contact maskedContact = [SELECT Id, Email FROM Contact WHERE Email = 'customer@realcompany.com' LIMIT 1];

        Test.startTest();

        // Execute the post-copy script
        EmailMaskingPostCopy postCopy = new EmailMaskingPostCopy();
        Test.testSandboxPostCopyScript(
                postCopy,
                UserInfo.getOrganizationId(),
                UserInfo.getOrganizationId(),
                'TestSandbox'
        );

        Test.stopTest();

        // Verify allowed contact email was NOT masked
        Contact allowedContactResult = [SELECT Email FROM Contact WHERE Id = :allowedContact.Id];
        System.assertEquals('testuser@example.com', allowedContactResult.Email,
                'Allowed contact email should not be masked');

        // Verify other contact email WAS masked
        Contact maskedContactResult = [SELECT Email FROM Contact WHERE Id = :maskedContact.Id];
        // Check for lowercase sandbox name since that's what gets generated
        System.assert(maskedContactResult.Email.toLowerCase().contains('testsandbox'),
                'Contact email should be masked with sandbox name: ' + maskedContactResult.Email);
        System.assert(maskedContactResult.Email.endsWith('.invalid'),
                'Masked email should end with .invalid: ' + maskedContactResult.Email);
        System.assertNotEquals('customer@realcompany.com', maskedContactResult.Email,
                'Original email should be masked');
    }

    @isTest
    static void testEmailMaskingWithLargeVolume() {
        // Delete setup data to avoid conflicts with count
        delete [SELECT Id FROM Contact];

        // Create bulk contacts
        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < 200; i++) {
            contacts.add(new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact' + i,
                    Email = 'test' + i + '@example.org'
            ));
        }
        insert contacts;

        Test.startTest();

        EmailMaskingPostCopy postCopy = new EmailMaskingPostCopy();
        Test.testSandboxPostCopyScript(
                postCopy,
                UserInfo.getOrganizationId(),
                UserInfo.getOrganizationId(),
                'BulkTest'
        );

        Test.stopTest();

        // Verify all were masked
        Integer maskedCount = [
                SELECT COUNT()
                FROM Contact
                WHERE Email LIKE '%BulkTest%'
        ];
        System.assertEquals(200, maskedCount, 'All contacts should be masked');

        // Additional verification - ensure none kept original emails
        Integer originalCount = [
                SELECT COUNT()
                FROM Contact
                WHERE Email LIKE '%@example.org'
        ];
        System.assertEquals(0, originalCount, 'No contacts should have original emails');
    }

    @isTest
    static void testAllowedEmailsNotMasked() {
        // Delete setup data to start fresh
        delete [SELECT Id FROM Contact];

        // Test with multiple allowed emails
        List<Contact> contacts = new List<Contact>();

        // Allowed emails
        contacts.add(new Contact(
                FirstName = 'Admin',
                LastName = 'User',
                Email = 'admin@example.com'  // Hard-coded allowed
        ));
        contacts.add(new Contact(
                FirstName = 'Test',
                LastName = 'User',
                Email = 'testuser@example.com'  // Hard-coded allowed
        ));

        // Should be masked
        contacts.add(new Contact(
                FirstName = 'Customer',
                LastName = 'Contact',
                Email = 'customer@customer.com'
        ));

        insert contacts;

        Test.startTest();

        EmailMaskingPostCopy postCopy = new EmailMaskingPostCopy();
        Test.testSandboxPostCopyScript(
                postCopy,
                UserInfo.getOrganizationId(),
                UserInfo.getOrganizationId(),
                'AllowedTest'
        );

        Test.stopTest();

        // Verify allowed emails were NOT masked
        List<Contact> allowedContacts = [
                SELECT Email
                FROM Contact
                WHERE Email IN ('admin@example.com', 'testuser@example.com')
        ];
        System.assertEquals(2, allowedContacts.size(), 'Should have 2 allowed contacts');
        for (Contact c : allowedContacts) {
            System.assert(
                    c.Email == 'admin@example.com' || c.Email == 'testuser@example.com',
                    'Allowed emails should not be masked: ' + c.Email
            );
        }

        // Verify non-allowed email WAS masked
        List<Contact> maskedContacts = [
                SELECT Email
                FROM Contact
                WHERE Email LIKE '%AllowedTest%'
        ];
        System.assertEquals(1, maskedContacts.size(), 'Should have 1 masked contact');
    }
}