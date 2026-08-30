CREATE TABLE IF NOT EXISTS `radio_stations` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `frequency` VARCHAR(20) NOT NULL UNIQUE,
    `name` VARCHAR(30) NOT NULL,
    `owner_citizenid` VARCHAR(50) NOT NULL,
    `is_live` TINYINT(1) NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS `radio_hosts` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `station_id` INT NOT NULL,
    `citizenid` VARCHAR(50) NOT NULL,
    FOREIGN KEY (`station_id`) REFERENCES `radio_stations`(`id`) ON DELETE CASCADE
);
