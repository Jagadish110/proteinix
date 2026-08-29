"use server";

import { createClient } from "@supabase/supabase-js";

// Server-side client (uses same anon key since we allow public inserts via RLS)
const supabase = createClient(
  process.env.NEXT_PUBLIC_SUPABASE_URL!,
  process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
);

export async function joinWaitlist(
  _prevState: { success: boolean; message: string } | null,
  formData: FormData
) {
  const email = (formData.get("email") as string)?.trim().toLowerCase();

  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return { success: false, message: "Please enter a valid email address." };
  }

  const { error } = await supabase
    .from("waitlist")
    .insert({ email, source: "web" });

  if (error) {
    // Unique violation = already signed up
    if (error.code === "23505") {
      return {
        success: true,
        message: "You're already on the list! We'll be in touch. 🎉",
      };
    }
    console.error("Waitlist insert error:", error);
    return {
      success: false,
      message: "Something went wrong. Please try again.",
    };
  }

  return {
    success: true,
    message: "You're in! We'll notify you the moment Proteinix launches. 🚀",
  };
}
