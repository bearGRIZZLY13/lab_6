#!/bin/bash

# Лабораторная работа №6. Архиватор логов
# Скрипт находит все файлы .log в указанной директории,

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Функция: показать справку
show_help() {
    echo "Использование: $0 [ОПЦИИ] [ДИРЕКТОРИЯ]"
    echo ""
    echo "Опции:"
    echo "  -h, --help      Показать эту справку"
    echo "  -d DAYS         Количество дней (по умолчанию 7)"
    echo "  -o DIR          Директория для сохранения архива (по умолчанию текущая)"
    echo "  -v, --verbose   Подробный вывод"
    echo ""
    echo "Примеры:"
    echo "  $0 /var/log                    # архивировать логи из /var/log старше 7 дней"
    echo "  $0 -d 30 /var/log              # архивировать старше 30 дней"
    echo "  $0 -d 7 -o /backup /var/log    # сохранить архив в /backup"
    echo "  $0 -v /var/log                 # подробный вывод"
}

# Функция: вывод сообщения с цветом (если включён verbose)
log() {
    local level=$1
    local msg=$2
    if [[ "$VERBOSE" == "true" ]]; then
        case $level in
            "INFO")  echo -e "${GREEN}[INFO]${NC} $msg" ;;
            "WARN")  echo -e "${YELLOW}[WARN]${NC} $msg" ;;
            "ERROR") echo -e "${RED}[ERROR]${NC} $msg" ;;
            *)       echo "$msg" ;;
        esac
    fi
}

# Функция: проверка существования директории

check_directory() {
    local dir=$1
    if [[ ! -d "$dir" ]]; then
        echo -e "${RED}[ОШИБКА]${NC} Директория '$dir' не существует!"
        exit 1
    fi
    if [[ ! -r "$dir" ]]; then
        echo -e "${RED}[ОШИБКА]${NC} Нет прав на чтение директории '$dir'!"
        exit 1
    fi
}

# Функция: создание резервной копии

create_backup() {
    local search_dir=$1
    local days=$2
    local output_dir=$3
    
    # Формируем имя архива: logs_backup_2026-05-27.tar.gz
    local date_suffix=$(date +%Y-%m-%d)
    local archive_name="logs_backup_${date_suffix}.tar.gz"
    local archive_path="${output_dir}/${archive_name}"
    
    # Создаём временный файл со списком файлов
    local temp_list="/tmp/logs_to_backup_$$.txt"
    
    log "INFO" "Поиск файлов .log в директории: $search_dir"
    log "INFO" "Возраст файлов: более $days дней"
    
    # Ищем файлы .log старше указанного количества дней
    # -type f   : только файлы
    # -name "*.log" : с расширением .log
    # -mtime +$days : изменённые более $days дней назад
    find "$search_dir" -type f -name "*.log" -mtime "+$days" > "$temp_list"
    
    # Подсчитываем количество найденных файлов
    local file_count=$(wc -l < "$temp_list")
    
    if [[ $file_count -eq 0 ]]; then
        log "WARN" "Файлы .log старше $days дней не найдены в '$search_dir'"
        rm -f "$temp_list"
        return 0
    fi
    
    log "INFO" "Найдено файлов для архивации: $file_count"
    
    # Выводим список файлов (если verbose)
    if [[ "$VERBOSE" == "true" ]]; then
        echo "Список файлов для архивации:"
        cat "$temp_list" | head -20
        if [[ $file_count -gt 20 ]]; then
            echo "... и ещё $((file_count - 20)) файлов"
        fi
    fi
    
    # Создаём архив
    log "INFO" "Создание архива: $archive_path"
    
    # tar -czf : создать архив сжатый gzip
    # -T "$temp_list" : взять список файлов из файла
    # 2>/dev/null : скрыть предупреждения (например, о потере метаданных)
    tar -czf "$archive_path" -T "$temp_list" 2>/dev/null
    
    # Проверяем результат создания архива
    if [[ $? -eq 0 && -f "$archive_path" ]]; then
        local archive_size=$(du -h "$archive_path" | cut -f1)
        log "INFO" "Архив успешно создан. Размер: $archive_size"
        
        # Спрашиваем, удалить ли исходные файлы
        if [[ "$DELETE_ORIGINAL" == "true" ]]; then
            log "INFO" "Удаление исходных файлов..."
            while IFS= read -r file; do
                rm -f "$file"
            done < "$temp_list"
            log "INFO" "Исходные файлы удалены"
        else
            log "INFO" "Исходные файлы сохранены (используйте -d для удаления)"
        fi
    else
        log "ERROR" "Не удалось создать архив!"
        rm -f "$temp_list"
        return 1
    fi
    
    # Очистка временного файла
    rm -f "$temp_list"
    
    echo -e "${GREEN}[ГОТОВО]${NC} Архив сохранён: $archive_path"
    return 0
}

# ПАРСИНГ АРГУМЕНТОВ КОМАНДНОЙ СТРОКИ

# Значения по умолчанию
SEARCH_DIR=""
DAYS=7
OUTPUT_DIR="."
VERBOSE="false"
DELETE_ORIGINAL="false"

# Функция для парсинга аргументов
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -d)
                DAYS="$2"
                shift 2
                ;;
            -o)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            -v|--verbose)
                VERBOSE="true"
                shift
                ;;
            --delete)
                DELETE_ORIGINAL="true"
                shift
                ;;
            -*)
                echo -e "${RED}[ОШИБКА]${NC} Неизвестная опция: $1"
                show_help
                exit 1
                ;;
            *)
                SEARCH_DIR="$1"
                shift
                ;;
        esac
    done
}

# Вызываем парсинг аргументов
parse_args "$@"

# Проверка: директория для поиска обязательна
if [[ -z "$SEARCH_DIR" ]]; then
    echo -e "${RED}[ОШИБКА]${NC} Не указана директория для поиска!"
    echo ""
    show_help
    exit 1
fi

# Проверка: количество дней должно быть положительным числом
if [[ ! "$DAYS" =~ ^[0-9]+$ ]] || [[ "$DAYS" -lt 1 ]]; then
    echo -e "${RED}[ОШИБКА]${NC} Количество дней должно быть положительным числом!"
    exit 1
fi

# Проверка существования и прав доступа
check_directory "$SEARCH_DIR"
check_directory "$OUTPUT_DIR"

# ЗАПУСК ОСНОВНОЙ ФУНКЦИИ

echo "================================================================="
echo "Архиватор логов"
echo "================================================================="
echo "Директория поиска:   $SEARCH_DIR"
echo "Возраст файлов:      более $DAYS дней"
echo "Директория архива:   $OUTPUT_DIR"
echo "Подробный вывод:     $VERBOSE"
echo "================================================================="

create_backup "$SEARCH_DIR" "$DAYS" "$OUTPUT_DIR"

exit 0
