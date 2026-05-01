"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.RESERVE_ABI = exports.TRANSFER_ABI = exports.ROLES_ABI = void 0;
var viem_1 = require("viem");
exports.ROLES_ABI = (0, viem_1.parseAbi)([
    'function checkRole(address _wallet, bytes32 _requiredRole) external view returns (bool)',
    'function setParticipant(address _wallet, bytes32 _role, bytes32 _groupId, bool _isActive, string memory _secret) external',
    'function ROLE_ADMIN() external view returns (bytes32)',
    'function ROLE_TRADER() external view returns (bytes32)',
    'function ROLE_SETTLEMENT() external view returns (bytes32)'
]);
exports.TRANSFER_ABI = (0, viem_1.parseAbi)([
    'function logTransfer(address _to, uint256 _amount, bytes32 _reference, string memory _secret) external',
    'function getTransferHistory() external view returns ((uint256 amount, bytes32 ref, uint256 timestamp, address authorizedBy)[])'
]);
exports.RESERVE_ABI = (0, viem_1.parseAbi)([
    'function release(address to, uint256 amount, bytes32 reason, string memory _secret) external',
    'function reserveBalance() external view returns (uint256)'
]);
