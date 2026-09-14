import { randomBytes } from "crypto";
import { ethers } from "ethers";

const salt = ethers.toBigInt("0x" + randomBytes(32).toString("hex"));

console.log("salt:", salt.toString());