import { createHmac, timingSafeEqual } from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import Razorpay from "razorpay";

initializeApp();

const db = getFirestore();
const razorpayKeyId = defineSecret("RAZORPAY_KEY_ID");
const razorpayKeySecret = defineSecret("RAZORPAY_KEY_SECRET");

type CartRequestItem = {
  productId: string;
  selectedWeight: number;
  quantity: number;
};

function getCustomerId(phoneNumber: unknown): string {
  if (typeof phoneNumber !== "string" || phoneNumber.trim().length === 0) {
    throw new HttpsError("unauthenticated", "A verified phone number is required.");
  }
  return phoneNumber.replace(/^\+91/, "");
}

function getRazorpay(): Razorpay {
  return new Razorpay({
    key_id: razorpayKeyId.value(),
    key_secret: razorpayKeySecret.value(),
  });
}

function getIndiaOrderTimestamp(date: Date): string {
  const indiaTime = new Date(date.getTime() + 330 * 60 * 1000);
  const day = String(indiaTime.getUTCDate()).padStart(2, "0");
  const month = String(indiaTime.getUTCMonth() + 1).padStart(2, "0");
  const year = String(indiaTime.getUTCFullYear()).slice(-2);
  const hours = String(indiaTime.getUTCHours()).padStart(2, "0");
  const minutes = String(indiaTime.getUTCMinutes()).padStart(2, "0");
  const seconds = String(indiaTime.getUTCSeconds()).padStart(2, "0");
  return `${day}${month}${year}-${hours}${minutes}${seconds}`;
}

async function getReadableOrderRef(customerId: string) {
  const baseId = `${customerId}-${getIndiaOrderTimestamp(new Date())}`;
  let orderId = baseId;
  let suffix = 2;

  while (await db.collection("Orders").doc(orderId).get().then((doc) => doc.exists)) {
    orderId = `${baseId}-${suffix}`;
    suffix += 1;
  }

  return db.collection("Orders").doc(orderId);
}

export const createPaymentOrder = onCall(
  { secrets: [razorpayKeyId, razorpayKeySecret] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in before checkout.");
    }

    const data = request.data as {
      addressId?: unknown;
      items?: unknown;
    };
    const customerId = getCustomerId(request.auth.token.phone_number);

    if (typeof data.addressId !== "string" || data.addressId.length === 0) {
      throw new HttpsError("invalid-argument", "A saved address is required.");
    }
    if (!Array.isArray(data.items) || data.items.length === 0 || data.items.length > 50) {
      throw new HttpsError("invalid-argument", "The basket is empty or invalid.");
    }

    const addressRef = db
      .collection("CustomerDetails")
      .doc(customerId)
      .collection("Address")
      .doc(data.addressId);
    const addressSnapshot = await addressRef.get();
    if (!addressSnapshot.exists) {
      throw new HttpsError("not-found", "The selected delivery address was not found.");
    }

    const requestedItems = data.items as CartRequestItem[];
    const orderItems: Array<Record<string, unknown>> = [];
    let totalRupees = 0;

    for (const item of requestedItems) {
      if (
        typeof item.productId !== "string" ||
        !Number.isInteger(item.quantity) || item.quantity < 1 || item.quantity > 99 ||
        !Number.isInteger(item.selectedWeight) || item.selectedWeight < 1
      ) {
        throw new HttpsError("invalid-argument", "The basket contains an invalid item.");
      }

      const productSnapshot = await db.collection("Products").doc(item.productId).get();
      const product = productSnapshot.data();
      if (!productSnapshot.exists || product?.active === false || product?.stock === false) {
        throw new HttpsError("failed-precondition", "A basket item is unavailable.");
      }
      if (typeof product?.price !== "number" || product.price < 0) {
        throw new HttpsError("failed-precondition", "A basket item has invalid pricing.");
      }

      const unitPrice = product.unit?.toLowerCase() === "kg"
        ? product.price * item.selectedWeight / 1000
        : product.price;
      const lineTotal = unitPrice * item.quantity;
      totalRupees += lineTotal;
      orderItems.push({
        productId: item.productId,
        name: product.name_en ?? item.productId,
        unit: product.unit ?? "kg",
        selectedWeight: item.selectedWeight,
        quantity: item.quantity,
        unitPrice: Math.round(unitPrice * 100) / 100,
        totalPrice: Math.round(lineTotal * 100) / 100,
      });
    }

    const amount = Math.round(totalRupees * 100);
    if (!Number.isSafeInteger(amount) || amount < 100) {
      throw new HttpsError("failed-precondition", "The payment amount must be at least ₹1.");
    }

    const orderRef = await getReadableOrderRef(customerId);
    const razorpayOrder = await getRazorpay().orders.create({
      amount,
      currency: "INR",
      receipt: orderRef.id,
      notes: { appOrderId: orderRef.id, uid: request.auth.uid },
    });

    await orderRef.set({
      uid: request.auth.uid,
      customerId,
      addressId: addressRef.id,
      address: addressSnapshot.data(),
      items: orderItems,
      amount,
      currency: "INR",
      status: "payment_pending",
      razorpayOrderId: razorpayOrder.id,
      createdAt: new Date(),
    });

    return {
      appOrderId: orderRef.id,
      orderId: razorpayOrder.id,
      amount,
      keyId: razorpayKeyId.value(),
    };
  },
);

export const verifyRazorPayPayment = onCall(
  { secrets: [razorpayKeySecret] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in to verify this payment.");
    }

    const data = request.data as {
      appOrderId?: unknown;
      paymentId?: unknown;
      orderId?: unknown;
      signature?: unknown;
    };
    if (
      typeof data.appOrderId !== "string" ||
      typeof data.paymentId !== "string" ||
      typeof data.orderId !== "string" ||
      typeof data.signature !== "string"
    ) {
      throw new HttpsError("invalid-argument", "The payment response is incomplete.");
    }

    const orderRef = db.collection("Orders").doc(data.appOrderId);
    const orderSnapshot = await orderRef.get();
    const order = orderSnapshot.data();
    if (!orderSnapshot.exists || order?.uid !== request.auth.uid) {
      throw new HttpsError("not-found", "The checkout order was not found.");
    }
    if (order.razorpayOrderId !== data.orderId) {
      throw new HttpsError("permission-denied", "The payment order does not match.");
    }

    const expectedSignature = createHmac("sha256", razorpayKeySecret.value())
      .update(`${data.orderId}|${data.paymentId}`)
      .digest("hex");
    const supplied = Buffer.from(data.signature, "hex");
    const expected = Buffer.from(expectedSignature, "hex");
    if (supplied.length !== expected.length || !timingSafeEqual(supplied, expected)) {
      throw new HttpsError("permission-denied", "Razorpay signature verification failed.");
    }

    await orderRef.update({
      status: "paid",
      razorpayPaymentId: data.paymentId,
      paidAt: new Date(),
    });

    return { status: "paid", appOrderId: data.appOrderId };
  },
);

export const getMyOrders = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to view your orders.");
  }

  const snapshot = await db
    .collection("Orders")
    .where("uid", "==", request.auth.uid)
    .limit(50)
    .get();

  return snapshot.docs
    .map((document) => {
      const order = document.data();
      return {
        id: document.id,
        amount: order.amount,
        currency: order.currency ?? "INR",
        status: order.status ?? "unknown",
        items: order.items ?? [],
        address: order.address ?? null,
        razorpayPaymentId: order.razorpayPaymentId ?? null,
        createdAtMillis: order.createdAt?.toMillis?.() ?? null,
      };
    })
    .sort((first, second) =>
      (second.createdAtMillis ?? 0) - (first.createdAtMillis ?? 0),
    );
});