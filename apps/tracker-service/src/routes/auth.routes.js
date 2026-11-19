import { Router } from "express";
import { loginHandler, registerHandler } from "../controllers/auth.controller.js";

export const authRouter = Router();
authRouter.post("/auth/signup", registerHandler);
authRouter.post("/auth/login", loginHandler);
