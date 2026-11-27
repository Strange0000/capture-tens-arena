import dns from "node:dns";
import mongoose from "mongoose";
import { env } from "../config/env.js";

export async function connectMongo() {
  mongoose.set("strictQuery", true);
  try {
    dns.setServers(["8.8.8.8", "1.1.1.1", "8.8.4.4"]);
  } catch (err) {
    console.warn("[MONGO] Could not configure custom DNS servers:", err);
  }
  await mongoose.connect(env.MONGO_URI);
}
