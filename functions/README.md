# Razorpay payment functions

These callable Firebase Functions create Razorpay orders from current Firestore
product prices and verify the Razorpay payment signature before marking an
order as paid.

Before deploying, configure the Razorpay Test Mode credentials as Firebase
secrets. The CLI prompts for each value; do not put the secret in source code,
the Flutter app, or a command-line argument:

```powershell
firebase functions:secrets:set RAZORPAY_KEY_ID --project dvgmeat
firebase functions:secrets:set RAZORPAY_KEY_SECRET --project dvgmeat
firebase deploy --only functions --project dvgmeat
```

Deploying Cloud Functions requires the Firebase project to use the Blaze plan.
Run the app only with test credentials until Razorpay account activation and
live credentials are ready.