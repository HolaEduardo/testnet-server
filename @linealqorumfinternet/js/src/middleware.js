import {SignerClient} from "./signer-client.js";

const signer = new SignerClient();

export async function authMiddleware(req, res, next) {
    try {
        const authorization = req.headers.authorization;

        if (!authorization) {
            return res.status(401).json({
                error: "Missing or invalid Authorization header",
            });
        }
        req.wallet = await signer.connectMachine(authorization);
        next();
    } catch (err) {
        console.error("[authMiddleware] Exception:", err);

        return res.status(401).json({
            error: "Authentication failed",
        });
    }

}

export async function authMiddlewareMachine(req, res, next) {
    try {
        const signer = new SignerClient();
        const authorization = req.headers.authorization;

        if (!authorization || !authorization.startsWith("Bearer ")) {
            return res.status(401).json({
                error: "Missing or invalid Authorization header",
            });
        }


        const user = await signer.connectMachine(authorization);
        if (user.smartAccountAddress !== "0x2d2E049BA37A7bE6383bd0B350eEA37341939548") {
            return res.status(401).json({
                error: "Authentication failed",
            });
        }

        // Dejamos la información del usuario disponible
        // para los siguientes handlers.
        req.wallet = user;
        next();
    } catch (err) {
        console.error("[authMiddleware] Exception:", err);

        return res.status(401).json({
            error: "Authentication failed",
        });
    }

}



