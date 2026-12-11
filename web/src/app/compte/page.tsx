import { redirect } from "next/navigation";

// "Mon compte" became "Profil": old links still work.
export default function AccountPage() {
  redirect("/profil");
}
