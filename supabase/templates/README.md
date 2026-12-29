# À Table · E-mails Supabase Auth

Dans Authentication → Email Templates, associer chaque objet au corps HTML correspondant. Copier les objets sans saut de ligne final.

| Modèle | Objet | Corps |
| --- | --- | --- |
| Confirm signup | confirmation.subject.txt | confirmation.html |
| Reset password | recovery.subject.txt | recovery.html |

Dans URL Configuration → Redirect URLs, autoriser exactement les deux liens Android suivants avant le déploiement mobile.

- `com.worldpeacemetta.macrotracker://confirm`
- `com.worldpeacemetta.macrotracker://recovery`

Conserver `{{ .ConfirmationURL }}` dans les boutons. Supabase vérifie le lien avant de rediriger vers Android. Vérifier que la confirmation des inscriptions par e-mail est activée et que le service SMTP autorise les destinataires prévus. Désactiver le suivi des clics qui réécrit les liens d’authentification.

Les deux modèles sont communs au web et au mobile. La métadonnée utilisateur `language` choisit le français pour `fr`, l’anglais sinon. Pour les comptes existants, choisir la langue dans Profil pour enregistrer la préférence. Le sélecteur hors connexion ne modifie aucun compte existant.

Avant la mise en production, sauvegarder les réglages actuels. Sur un projet de test, vérifier l’objet et le corps reçus dans les deux langues, puis tester un utilisateur sans métadonnée. Ouvrir les liens sur le téléphone à l’origine de la demande, application ouverte puis fermée. Vérifier la confirmation, l’arrivée dans le parcours de configuration et la connexion avec le nouveau mot de passe. Contrôler aussi les liens web. Tester le refus des liens déjà utilisés.
