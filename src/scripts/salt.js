import { randomBytes } from "crypto";
import { ethers } from "ethers";
import { keccak256, toHex } from 'viem';

const address = "0x5B38Da6a701c568545dCfcB03FcB875f56beddC4";
const salt = keccak256(toHex(address));
console.log("salt:", salt.toString());