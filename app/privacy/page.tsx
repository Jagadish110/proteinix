import type { Metadata } from "next";
import Nav from "@/components/Nav";
import Footer from "@/components/Footer";
import { T, H2, H3, P, UL } from "@/components/legal/Prose";

export const metadata: Metadata = {
  title: "Privacy Policy — Proteinix",
  description: "How Proteinix collects, uses, stores, and protects your information.",
};

export default function PrivacyPolicy() {
  return (
    <main>
      <Nav />

      <article className="pb-24 pt-36 md:pt-40">
        <div className="mx-auto max-w-[760px] px-6">
          <span className="eyebrow">Legal</span>
          <h1 className="mt-3.5 text-[34px] font-extrabold tracking-tight sm:text-[44px]">Privacy Policy</h1>
          <p className="mt-3 text-[15px] font-semibold text-on-surface-variant">
            Last updated: <T>August 20, 2026</T>
          </p>

          <p className="mt-6 text-[15px] leading-relaxed text-on-surface-variant">
            This Privacy Policy explains how Proteinix (&quot;we&quot;, &quot;our&quot;, &quot;the app&quot;)
            collects, uses, stores, and protects your information when you use the Proteinix mobile application.
          </p>

          <H2>1. Who we are</H2>
          <P>
            Proteinix is an AI-powered fitness and nutrition tracking app developed by{" "}
            <strong className="text-on-surface"><T>Jagadish</T></strong>, an independent developer based in{" "}
            <T>India</T>.
          </P>
          <P>
            Contact for privacy questions: <strong className="text-on-surface"><T>jagadishwarreddy.n@gmail.com</T></strong>
          </P>

          <H2>2. Information we collect</H2>

          <H3>Account information</H3>
          <UL>
            <li>Email address, and name if you sign up with email or Google Sign-In</li>
            <li>Phone number, if you sign up or verify using phone/OTP</li>
            <li>Authentication is handled by our backend provider (Supabase); we do not store your password in plain text</li>
          </UL>

          <H3>Profile and health information you provide</H3>
          <UL>
            <li>Age, gender, height, weight, fitness goal, and activity level</li>
            <li>Daily nutrition and fitness goals (calories, protein, carbs, fat, fiber, water, steps, sleep)</li>
            <li>Optional profile photo</li>
          </UL>

          <H3>Activity you log in the app</H3>
          <UL>
            <li>Meals you log (food name, quantity, calories, and macronutrients), including how each entry was logged (manual, photo scan, text, or voice)</li>
            <li>Daily summaries: calories consumed/burned, water intake, steps, sleep duration and quality, weight over time</li>
            <li>Chat messages you send to the AI Coach, and the AI&apos;s replies</li>
          </UL>

          <H3>Photos (food scanning)</H3>
          <P>
            When you use the camera to scan a meal, the photo is sent to <strong className="text-on-surface">Google&apos;s Gemini AI</strong> (via
            our secure backend) to identify the food and estimate its nutritional content. We do not permanently
            store the raw photo on our servers beyond what&apos;s needed to complete the scan and, if you choose
            to save the result, the nutrition data derived from it — not the original image.
          </P>

          <H3>Voice input (voice meal logging)</H3>
          <P>
            When you use voice logging, your device&apos;s microphone captures audio, which is converted to text
            using your device&apos;s speech recognition. Only the <strong className="text-on-surface">resulting text</strong> (e.g. &quot;two
            rotis and a bowl of dal&quot;) is sent to our AI for nutrition analysis — the audio recording itself is
            not uploaded to our servers.
          </P>

          <H3>Health &amp; fitness data from your device</H3>
          <P>
            With your permission, we read <strong className="text-on-surface">step count</strong> and{" "}
            <strong className="text-on-surface">sleep data</strong> from Android Health Connect to populate your
            daily activity and sleep summaries. This is read-only — we do not write data back to Health Connect on
            your behalf beyond what you log in-app.
          </P>

          <H3>Subscription and purchase information</H3>
          <P>
            If you subscribe to Proteinix Premium, your purchase is processed by{" "}
            <strong className="text-on-surface">Google Play Billing</strong>. We (via RevenueCat, our subscription
            management provider) receive your subscription status and entitlement — not your payment card details,
            which Google handles directly.
          </P>

          <H3>Diagnostic information</H3>
          <P>
            The app may keep a local, on-device log of recent errors to help us troubleshoot issues you report.
            This diagnostic log stays on your device unless you choose to share it with us for support purposes.
          </P>

          <H2>3. How we use your information</H2>
          <P>We use the information above to:</P>
          <UL>
            <li>Calculate your personalized nutrition and fitness goals</li>
            <li>Identify food from photos or descriptions and estimate calories/macros using AI</li>
            <li>Power the AI Coach&apos;s personalized advice, based on your logged data</li>
            <li>Track your progress over time (weight, nutrition, sleep, steps)</li>
            <li>Send reminder notifications you&apos;ve enabled (water, meals, sleep)</li>
            <li>Manage your subscription and restore purchases across devices</li>
            <li>Maintain and improve the app&apos;s reliability</li>
          </UL>

          <H2>4. Who we share information with</H2>
          <P>We share information only as needed to provide the app&apos;s features:</P>

          <div className="mb-4 overflow-x-auto rounded-2xl border border-outline">
            <table className="w-full min-w-[560px] border-collapse text-left text-[13.5px]">
              <thead>
                <tr className="border-b border-outline bg-surface-container">
                  <th className="px-4 py-3 font-extrabold">Third party</th>
                  <th className="px-4 py-3 font-extrabold">What&apos;s shared</th>
                  <th className="px-4 py-3 font-extrabold">Purpose</th>
                </tr>
              </thead>
              <tbody className="text-on-surface-variant">
                <tr className="border-b border-outline">
                  <td className="px-4 py-3 font-semibold text-on-surface">Google (Gemini API)</td>
                  <td className="px-4 py-3">Food photos, text meal descriptions, AI Coach chat messages</td>
                  <td className="px-4 py-3">AI-powered food recognition and nutrition coaching</td>
                </tr>
                <tr className="border-b border-outline">
                  <td className="px-4 py-3 font-semibold text-on-surface">Supabase (our backend provider)</td>
                  <td className="px-4 py-3">All account and app data</td>
                  <td className="px-4 py-3">Secure hosting, authentication, and database storage</td>
                </tr>
                <tr className="border-b border-outline">
                  <td className="px-4 py-3 font-semibold text-on-surface">RevenueCat</td>
                  <td className="px-4 py-3">Subscription/purchase status</td>
                  <td className="px-4 py-3">Managing your Premium subscription</td>
                </tr>
                <tr>
                  <td className="px-4 py-3 font-semibold text-on-surface">Google Play Billing / Google Sign-In</td>
                  <td className="px-4 py-3">Purchase transactions; sign-in identity</td>
                  <td className="px-4 py-3">Payments and authentication</td>
                </tr>
              </tbody>
            </table>
          </div>

          <P>
            We do not sell your personal information to third parties, and we do not share your data for
            advertising purposes.
          </P>
          <P>
            Your data is stored on servers located in{" "}
            <T>Mumbai, India (ap-south-1)</T>.
          </P>

          <H2>5. Data security</H2>
          <UL>
            <li>All data in transit between the app and our servers is encrypted (HTTPS/TLS)</li>
            <li>Your data is isolated at the database level so only you can access your own records (row-level security)</li>
            <li>API keys used for AI processing are never stored in the app itself — they&apos;re kept only on our secured backend</li>
            <li>We restrict and monitor access to sensitive operations like account deletion</li>
          </UL>
          <P>
            No method of transmission or storage is 100% secure, but we take reasonable, industry-standard
            measures to protect your information.
          </P>

          <H2>6. Your rights and choices</H2>
          <UL>
            <li>
              <strong className="text-on-surface">Access &amp; correct:</strong> You can view and edit your
              profile, goals, and logged data directly in the app at any time.
            </li>
            <li>
              <strong className="text-on-surface">Delete your account:</strong> You can permanently delete your
              account and all associated data at any time from Profile → Delete account. This immediately and
              permanently removes your profile, meal logs, daily summaries, weight history, AI Coach chat history,
              and photos from our systems. This action cannot be undone.
            </li>
            <li>
              <strong className="text-on-surface">Notifications:</strong> You can enable or disable reminder
              notifications in the app&apos;s settings.
            </li>
            <li>
              <strong className="text-on-surface">Data export/portability requests:</strong> Contact us at{" "}
              <T>jagadishwarreddy.n@gmail.com</T> if you&apos;d like a copy of your data.
            </li>
          </UL>

          <H2>7. Data retention</H2>
          <P>
            We retain your information for as long as your account is active. If you delete your account, your
            data is deleted immediately as described above. If you stop using the app without deleting your
            account, your data remains stored until you delete it or request deletion.
          </P>

          <H2>8. Children&apos;s privacy</H2>
          <P>
            Proteinix is not directed at children under <T>13</T>, and
            we do not knowingly collect information from children under that age. If you believe a child has
            provided us with personal information, contact us and we will delete it.
          </P>

          <H2>9. Changes to this policy</H2>
          <P>
            We may update this Privacy Policy from time to time. We&apos;ll update the &quot;Last updated&quot;
            date above, and for significant changes, we&apos;ll notify you through the app.
          </P>

          <H2>10. Contact us</H2>
          <P>If you have questions about this Privacy Policy or how your data is handled, contact us at:</P>
          <P>
            <strong className="text-on-surface"><T>jagadishwarreddy.n@gmail.com</T></strong>
          </P>
        </div>
      </article>

      <Footer />
    </main>
  );
}
