// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "../interfaces/IDEXRouter.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// Simula el comportamiento del Router de Uniswap/Pancake
contract MockDEXRouter is IDEXRouter {
    address public immutable POPCORNS_TOKEN;
    address public immutable INCOME_TOKEN;

    constructor(address _popcorns, address _income) {
        POPCORNS_TOKEN = _popcorns;
        INCOME_TOKEN = _income;
    }

    // Implementación necesaria para el PaymentRouter.sol
    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 /* deadline */
    ) external override returns (uint256[] memory amounts) {
        // En un swap real, esto sería INCOME_TOKEN -> POPCORNS_TOKEN
        require(path[0] == INCOME_TOKEN && path[1] == POPCORNS_TOKEN, "Mock: Invalid path");
        
        // El Router primero toma los tokens de ingreso
        IERC20(INCOME_TOKEN).transferFrom(msg.sender, address(this), amountIn);

        // Simulamos una tasa de swap fija (1 USDC = 20 POPCORNS)
        uint256 popcornsOut = amountIn * 20;

        require(popcornsOut >= amountOutMin, "Mock: Swap failed (slippage)");
        
        // Transferimos los POPCORNS resultantes al destino (que es el PaymentRouter)
        IERC20(POPCORNS_TOKEN).transfer(to, popcornsOut);

        amounts = new uint256[](2);
        amounts[0] = amountIn;
        amounts[1] = popcornsOut;
        return amounts;
    }

    // Funciones de liquidez no necesarias para esta prueba
    function addLiquidity(address, address, uint256, uint256, uint256, uint256, address, uint256) 
        external pure override 
        returns (uint256, uint256, uint256) 
    {
        revert("Not implemented");
    }
}