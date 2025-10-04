// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";

/**
 * @title MiniDEX
 * @dev Децентрализованная биржа с автоматическим маркет-мейкером (AMM)
 * Использует формулу x*y=k для определения цен
 */
contract MiniDEX is ReentrancyGuard {
    using SafeERC20 for IERC20;
    using Math for uint256;

    // Структура для хранения пула ликвидности
    struct Pool {
        IERC20 tokenA;
        IERC20 tokenB;
        uint256 reserveA;
        uint256 reserveB;
        uint256 totalSupply;
        mapping(address => uint256) balances;
    }

    // Маппинг для хранения пулов
    mapping(bytes32 => Pool) public pools;
    
    // Адрес владельца контракта
    address public owner;
    
    // Комиссия за своп (в базисных пунктах, например 30 = 0.3%)
    uint256 public swapFee = 30;
    
    // Максимальная комиссия
    uint256 public constant MAX_FEE = 1000; // 10%
    
    // События
    event PoolCreated(
        bytes32 indexed poolId,
        address indexed tokenA,
        address indexed tokenB
    );
    
    event LiquidityAdded(
        bytes32 indexed poolId,
        address indexed user,
        uint256 amountA,
        uint256 amountB,
        uint256 liquidity
    );
    
    event LiquidityRemoved(
        bytes32 indexed poolId,
        address indexed user,
        uint256 amountA,
        uint256 amountB,
        uint256 liquidity
    );
    
    event Swap(
        bytes32 indexed poolId,
        address indexed user,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOut
    );
    
    event FeeUpdated(uint256 newFee);

    // Модификаторы
    modifier onlyOwner() {
        require(msg.sender == owner, "MiniDEX: только владелец");
        _;
    }
    
    modifier poolExists(bytes32 poolId) {
        require(address(pools[poolId].tokenA) != address(0), "MiniDEX: пул не существует");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /**
     * @dev Создает новый пул ликвидности
     * @param tokenA Первый токен
     * @param tokenB Второй токен
     * @return poolId Идентификатор созданного пула
     */
    function createPool(IERC20 tokenA, IERC20 tokenB) external returns (bytes32 poolId) {
        require(address(tokenA) != address(0) && address(tokenB) != address(0), "MiniDEX: нулевой адрес токена");
        require(address(tokenA) != address(tokenB), "MiniDEX: одинаковые токены");
        
        // Создаем уникальный ID пула
        poolId = keccak256(abi.encodePacked(tokenA, tokenB));
        
        // Проверяем, что пул еще не существует
        require(address(pools[poolId].tokenA) == address(0), "MiniDEX: пул уже существует");
        
        // Инициализируем пул
        pools[poolId].tokenA = tokenA;
        pools[poolId].tokenB = tokenB;
        
        emit PoolCreated(poolId, address(tokenA), address(tokenB));
    }

    /**
     * @dev Добавляет ликвидность в пул
     * @param poolId Идентификатор пула
     * @param amountA Количество токена A
     * @param amountB Количество токена B
     * @return liquidity Количество LP токенов
     */
    function addLiquidity(
        bytes32 poolId,
        uint256 amountA,
        uint256 amountB
    ) external nonReentrant poolExists(poolId) returns (uint256 liquidity) {
        Pool storage pool = pools[poolId];
        
        require(amountA > 0 && amountB > 0, "MiniDEX: количество должно быть больше нуля");
        
        uint256 reserveA = pool.reserveA;
        uint256 reserveB = pool.reserveB;
        
        if (reserveA == 0 && reserveB == 0) {
            // Первое добавление ликвидности
            liquidity = Math.sqrt(amountA * amountB);
        } else {
            // Проверяем пропорции
            require(
                amountA * reserveB == amountB * reserveA,
                "MiniDEX: неправильные пропорции"
            );
            liquidity = Math.min(
                (amountA * pool.totalSupply) / reserveA,
                (amountB * pool.totalSupply) / reserveB
            );
        }
        
        require(liquidity > 0, "MiniDEX: недостаточно ликвидности");
        
        // Переводим токены от пользователя
        pool.tokenA.safeTransferFrom(msg.sender, address(this), amountA);
        pool.tokenB.safeTransferFrom(msg.sender, address(this), amountB);
        
        // Обновляем резервы и балансы
        pool.reserveA += amountA;
        pool.reserveB += amountB;
        pool.totalSupply += liquidity;
        pool.balances[msg.sender] += liquidity;
        
        emit LiquidityAdded(poolId, msg.sender, amountA, amountB, liquidity);
    }

    /**
     * @dev Удаляет ликвидность из пула
     * @param poolId Идентификатор пула
     * @param liquidity Количество LP токенов для сжигания
     * @return amountA Количество токена A
     * @return amountB Количество токена B
     */
    function removeLiquidity(
        bytes32 poolId,
        uint256 liquidity
    ) external nonReentrant poolExists(poolId) returns (uint256 amountA, uint256 amountB) {
        Pool storage pool = pools[poolId];
        
        require(liquidity > 0, "MiniDEX: количество должно быть больше нуля");
        require(pool.balances[msg.sender] >= liquidity, "MiniDEX: недостаточно LP токенов");
        
        // Вычисляем количество токенов для возврата
        amountA = (liquidity * pool.reserveA) / pool.totalSupply;
        amountB = (liquidity * pool.reserveB) / pool.totalSupply;
        
        require(amountA > 0 && amountB > 0, "MiniDEX: недостаточно резервов");
        
        // Обновляем балансы и резервы
        pool.balances[msg.sender] -= liquidity;
        pool.totalSupply -= liquidity;
        pool.reserveA -= amountA;
        pool.reserveB -= amountB;
        
        // Переводим токены пользователю
        pool.tokenA.safeTransfer(msg.sender, amountA);
        pool.tokenB.safeTransfer(msg.sender, amountB);
        
        emit LiquidityRemoved(poolId, msg.sender, amountA, amountB, liquidity);
    }

    /**
     * @dev Выполняет обмен токенов
     * @param poolId Идентификатор пула
     * @param tokenIn Адрес токена для обмена
     * @param amountIn Количество токенов для обмена
     * @param minAmountOut Минимальное количество токенов на выходе
     * @return amountOut Количество токенов на выходе
     */
    function swap(
        bytes32 poolId,
        address tokenIn,
        uint256 amountIn,
        uint256 minAmountOut
    ) external nonReentrant poolExists(poolId) returns (uint256 amountOut) {
        Pool storage pool = pools[poolId];
        
        require(amountIn > 0, "MiniDEX: количество должно быть больше нуля");
        require(
            tokenIn == address(pool.tokenA) || tokenIn == address(pool.tokenB),
            "MiniDEX: неподдерживаемый токен"
        );
        
        bool isTokenA = tokenIn == address(pool.tokenA);
        IERC20 tokenOut = isTokenA ? pool.tokenB : pool.tokenA;
        uint256 reserveIn = isTokenA ? pool.reserveA : pool.reserveB;
        uint256 reserveOut = isTokenA ? pool.reserveB : pool.reserveA;
        
        // Вычисляем комиссию
        uint256 amountInWithFee = amountIn * (10000 - swapFee) / 10000;
        
        // Вычисляем количество токенов на выходе по формуле x*y=k
        amountOut = (amountInWithFee * reserveOut) / (reserveIn + amountInWithFee);
        
        require(amountOut >= minAmountOut, "MiniDEX: недостаточно токенов на выходе");
        require(amountOut <= reserveOut, "MiniDEX: недостаточно резервов");
        
        // Переводим токены от пользователя
        IERC20(tokenIn).safeTransferFrom(msg.sender, address(this), amountIn);
        
        // Обновляем резервы
        if (isTokenA) {
            pool.reserveA += amountIn;
            pool.reserveB -= amountOut;
        } else {
            pool.reserveB += amountIn;
            pool.reserveA -= amountOut;
        }
        
        // Переводим токены пользователю
        tokenOut.safeTransfer(msg.sender, amountOut);
        
        emit Swap(poolId, msg.sender, tokenIn, address(tokenOut), amountIn, amountOut);
    }

    /**
     * @dev Получает количество токенов на выходе для заданного количества на входе
     * @param poolId Идентификатор пула
     * @param tokenIn Адрес токена для обмена
     * @param amountIn Количество токенов для обмена
     * @return amountOut Количество токенов на выходе
     */
    function getAmountOut(
        bytes32 poolId,
        address tokenIn,
        uint256 amountIn
    ) external view poolExists(poolId) returns (uint256 amountOut) {
        Pool storage pool = pools[poolId];
        
        require(
            tokenIn == address(pool.tokenA) || tokenIn == address(pool.tokenB),
            "MiniDEX: неподдерживаемый токен"
        );
        
        bool isTokenA = tokenIn == address(pool.tokenA);
        uint256 reserveIn = isTokenA ? pool.reserveA : pool.reserveB;
        uint256 reserveOut = isTokenA ? pool.reserveB : pool.reserveA;
        
        if (reserveIn == 0 || reserveOut == 0) {
            return 0;
        }
        
        uint256 amountInWithFee = amountIn * (10000 - swapFee) / 10000;
        amountOut = (amountInWithFee * reserveOut) / (reserveIn + amountInWithFee);
    }

    /**
     * @dev Получает информацию о пуле
     * @param poolId Идентификатор пула
     * @return tokenA Адрес токена A
     * @return tokenB Адрес токена B
     * @return reserveA Резерв токена A
     * @return reserveB Резерв токена B
     * @return totalSupply Общее количество LP токенов
     */
    function getPoolInfo(bytes32 poolId) external view poolExists(poolId) returns (
        address tokenA,
        address tokenB,
        uint256 reserveA,
        uint256 reserveB,
        uint256 totalSupply
    ) {
        Pool storage pool = pools[poolId];
        return (
            address(pool.tokenA),
            address(pool.tokenB),
            pool.reserveA,
            pool.reserveB,
            pool.totalSupply
        );
    }

    /**
     * @dev Получает баланс LP токенов пользователя
     * @param poolId Идентификатор пула
     * @param user Адрес пользователя
     * @return balance Баланс LP токенов
     */
    function getUserBalance(bytes32 poolId, address user) external view poolExists(poolId) returns (uint256 balance) {
        return pools[poolId].balances[user];
    }

    /**
     * @dev Обновляет комиссию за своп (только владелец)
     * @param newFee Новая комиссия в базисных пунктах
     */
    function updateSwapFee(uint256 newFee) external onlyOwner {
        require(newFee <= MAX_FEE, "MiniDEX: комиссия слишком высока");
        swapFee = newFee;
        emit FeeUpdated(newFee);
    }

    /**
     * @dev Создает пул и добавляет начальную ликвидность
     * @param tokenA Первый токен
     * @param tokenB Второй токен
     * @param amountA Количество токена A
     * @param amountB Количество токена B
     * @return poolId Идентификатор созданного пула
     * @return liquidity Количество LP токенов
     */
    function createPoolAndAddLiquidity(
        IERC20 tokenA,
        IERC20 tokenB,
        uint256 amountA,
        uint256 amountB
    ) external returns (bytes32 poolId, uint256 liquidity) {
        poolId = createPool(tokenA, tokenB);
        liquidity = addLiquidity(poolId, amountA, amountB);
    }
}
