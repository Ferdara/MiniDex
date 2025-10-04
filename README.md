# MiniDEX - Мини-децентрализованная биржа

Мини-DEX контракт для обмена ERC20 токенов с использованием автоматического маркет-мейкера (AMM) и формулы x*y=k.

## Особенности

- ✅ **Своп токенов**: Обмен ERC20 токенов через AMM механизм
- ✅ **Добавление ликвидности**: Предоставление ликвидности в пулы
- ✅ **Удаление ликвидности**: Вывод ликвидности из пулов
- ✅ **Защита от reentrancy**: Использование ReentrancyGuard от OpenZeppelin
- ✅ **Формула x*y=k**: Классическая формула для определения цен
- ✅ **LP токены**: Токены ликвидности для отслеживания доли в пуле
- ✅ **Комиссии**: Настраиваемая комиссия за свопы
- ✅ **События**: Полное логирование всех операций

## Структура проекта

```
├── MiniDEX.sol          # Основной контракт DEX
├── TestToken.sol        # Тестовый ERC20 токен
├── MiniDEXDemo.sol      # Демонстрационный контракт
├── package.json         # Зависимости Node.js
├── hardhat.config.js    # Конфигурация Hardhat
└── README.md           # Документация
```

## Установка и запуск

1. Установите зависимости:
```bash
npm install
```

2. Скомпилируйте контракты:
```bash
npm run compile
```

3. Запустите тесты:
```bash
npm run test
```

4. Разверните контракты:
```bash
npm run deploy
```

## Основные функции

### Создание пула
```solidity
function createPool(IERC20 tokenA, IERC20 tokenB) external returns (bytes32 poolId)
```

### Добавление ликвидности
```solidity
function addLiquidity(bytes32 poolId, uint256 amountA, uint256 amountB) external returns (uint256 liquidity)
```

### Удаление ликвидности
```solidity
function removeLiquidity(bytes32 poolId, uint256 liquidity) external returns (uint256 amountA, uint256 amountB)
```

### Обмен токенов
```solidity
function swap(bytes32 poolId, address tokenIn, uint256 amountIn, uint256 minAmountOut) external returns (uint256 amountOut)
```

## Безопасность

- **ReentrancyGuard**: Защита от повторного входа
- **SafeERC20**: Безопасные вызовы ERC20 токенов
- **Проверки**: Валидация всех входных параметров
- **События**: Полное логирование для аудита

## Формула ценообразования

Контракт использует классическую формулу AMM x*y=k:

- `x` - резерв первого токена
- `y` - резерв второго токена  
- `k` - константа произведения

При обмене: `(x + Δx) * (y - Δy) = k`

## Комиссии

- Комиссия за своп настраивается владельцем контракта
- Максимальная комиссия: 10% (1000 базисных пунктов)
- Комиссия по умолчанию: 0.3% (30 базисных пунктов)

## Лицензия

MIT License
