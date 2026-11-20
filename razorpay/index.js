// /**
//  * Import function triggers from their respective submodules:
//  *
//  * const {onCall} = require("firebase-functions/v2/https");
//  * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
//  *
//  * See a full list of supported triggers at https://firebase.google.com/docs/functions
//  */

// const {setGlobalOptions} = require("firebase-functions");
// const {onRequest} = require("firebase-functions/https");
// const logger = require("firebase-functions/logger");

// // For cost control, you can set the maximum number of containers that can be
// // running at the same time. This helps mitigate the impact of unexpected
// // traffic spikes by instead downgrading performance. This limit is a
// // per-function limit. You can override the limit for each function using the
// // `maxInstances` option in the function's options, e.g.
// // `onRequest({ maxInstances: 5 }, (req, res) => { ... })`.
// // NOTE: setGlobalOptions does not apply to functions using the v1 API. V1
// // functions should each use functions.runWith({ maxInstances: 10 }) instead.
// // In the v1 API, each function can only serve one request per container, so
// // this will be the maximum concurrent request count.
// setGlobalOptions({ maxInstances: 10 });

// // Create and deploy your first functions
// // https://firebase.google.com/docs/functions/get-started

// // exports.helloWorld = onRequest((request, response) => {
// //   logger.info("Hello logs!", {structuredData: true});
// //   response.send("Hello from Firebase!");
// // });


const {onCall, HttpsError} =
  require("firebase-functions/v2/https");

const {defineSecret} =
  require("firebase-functions/params");

const {initializeApp} =
  require("firebase-admin/app");

const {getFirestore, FieldValue} =
  require("firebase-admin/firestore");

const Razorpay = require("razorpay");

initializeApp();

const db = getFirestore();

const razorpayKeyId =
  defineSecret("RAZORPAY_KEY_ID");

const razorpayKeySecret =
  defineSecret("RAZORPAY_KEY_SECRET");

exports.createRazorpayOrder = onCall(
    {
      secrets: [razorpayKeyId, razorpayKeySecret],
      maxInstances: 5,
    },
    async (request) => {
      if (!request.auth) {
        throw new HttpsError(
            "unauthenticated",
            "Please login first.",
        );
      }

      const orderId = request.data.orderId;

      if (
        typeof orderId !== "string" ||
      !orderId.trim()
      ) {
        throw new HttpsError(
            "invalid-argument",
            "Valid order ID is required.",
        );
      }

      const orderRef = db.collection("Orders").doc(orderId);

      const orderSnapshot = await orderRef.get();

      if (!orderSnapshot.exists) {
        throw new HttpsError(
            "not-found",
            "Order not found.",
        );
      }

      const orderData = orderSnapshot.data();

      if (orderData.userId !== request.auth.uid) {
        throw new HttpsError(
            "permission-denied",
            "You cannot pay for this order.",
        );
      }

      if (orderData.paymentStatus !== "PENDING") {
        throw new HttpsError(
            "failed-precondition",
            "Order is not awaiting payment.",
        );
      }

      const amountInPaise = Math.round(
          Number(orderData.totalAmount) * 100,
      );

      if (
        !Number.isSafeInteger(amountInPaise) ||
      amountInPaise <= 0
      ) {
        throw new HttpsError(
            "invalid-argument",
            "Invalid order amount.",
        );
      }

      const razorpay = new Razorpay({
        key_id: razorpayKeyId.value(),
        key_secret: razorpayKeySecret.value(),
      });

      const razorpayOrder = await razorpay.orders.create({
        amount: amountInPaise,
        currency: "INR",
        receipt: orderId.substring(0, 40),
      });

      await orderRef.update({
        razorpayOrderId: razorpayOrder.id,
        paymentMethod: "RAZORPAY",
        updatedAt: FieldValue.serverTimestamp(),
      });

      return {
        keyId: razorpayKeyId.value(),
        razorpayOrderId: razorpayOrder.id,
        amount: razorpayOrder.amount,
        currency: razorpayOrder.currency,
      };
    },
);
