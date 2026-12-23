import { createContext, useContext } from "react";
import type { Profile } from "./api";
import type { Change } from "./ui";
export const Portal = createContext<{
  me: Profile;
  revision: number;
  edit: (s: Change) => void;
  refresh: () => void;
  logout: () => void;
}>(null!);
export const usePortal = () => useContext(Portal);
