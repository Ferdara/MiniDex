// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./MiniDEX.sol";
import "./TestToken.sol";

/**
 * @title MiniDEXDemo
 * @dev Демонстрационный контракт для тестирования MiniDEX
 */
contract MiniDEXDemo {
    MiniDEX public dex;
    TestToken public tokenA;
    TestToken public tokenB;
    
    bytes32 public poolId;
    
    event DemoInitialized(address dex, address tokenA, address tokenB, bytes32 poolId);
    event LiquidityAdded(address user, uint256 amountA, uint256 amountB);
    event SwapExecuted(address user, address tokenIn, uint256 amountIn, uint256 amountOut);
    
    constructor() {
        // Создаем DEX
        dex = new MiniDEX();
        
        // Создаем тестовые токены
        tokenA = new TestToken("Token A", "TKA", 18, 1000000 * 10**18);
        tokenB = new TestToken("Token B", "TKB", 18, 1000000 * 10**18);
        
        // Создаем пул
        poolId = dex.createPool(tokenA, tokenB);
        
        emit DemoInitialized(address(dex), address(tokenA), address(tokenB), poolId);
    }
    
    /**
     * @dev Добавляет ликвидность в пул (для демонстрации)
     * @param amountA Количество токена A
     * @param amountB Количество токена B
     */
    function addLiquidityDemo(uint256 amountA, uint256 amountB) external {
        require(amountA > 0 && amountB > 0, "Количество должно быть больше нуля");
        
        // Переводим токены на DEX
        tokenA.transferFrom(msg.sender, address(dex), amountA);
        tokenB.transferFrom(msg.sender, address(dex), amountB);
        
        // Добавляем ликвидность
        uint256 liquidity = dex.addLiquidity(poolId, amountA, amountB);
        
        emit LiquidityAdded(msg.sender, amountA, amountB);
    }
    
    /**
     * @dev Выполняет своп (для демонстрации)
     * @param tokenIn Адрес токена для обмена
     * @param amountIn Количество токенов для обмена
     */
    function swapDemo(address tokenIn, uint256 amountIn) external {
        require(amountIn > 0, "Количество должно быть больше нуля");
        require(tokenIn == address(tokenA) || tokenIn == address(tokenB), "Неподдерживаемый токен");
        
        // Переводим токены на DEX
        IERC20(tokenIn).transferFrom(msg.sender, address(dex), amountIn);
        
        // Выполняем своп
        uint256 amountOut = dex.swap(poolId, tokenIn, amountIn, 0);
        
        emit SwapExecuted(msg.sender, tokenIn, amountIn, amountOut);
    }
    
    /**
     * @dev Получает информацию о пуле
     */
    function getPoolInfo() external view returns (
        address tokenA,
        address tokenB,
        uint256 reserveA,
        uint256 reserveB,
        uint256 totalSupply
    ) {
        return dex.getPoolInfo(poolId);
    }
    
    /**
     * @dev Получает баланс пользователя
     */
    function getUserBalance(address user) external view returns (uint256) {
        return dex.getUserBalance(poolId, user);
    }
    
    /**
     * @dev Получает количество токенов на выходе
     */
    function getAmountOut(address tokenIn, uint256 amountIn) external view returns (uint256) {
        return dex.getAmountOut(poolId, tokenIn, amountIn);
    }
}
