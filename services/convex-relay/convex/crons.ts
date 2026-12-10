import { cronJobs } from "convex/server";
import { internal } from "./_generated/api";

const crons = cronJobs();
crons.interval("limpar sessões de login vencidas", { minutes: 5 }, internal.sessoes_login.limpar, {});
export default crons;
