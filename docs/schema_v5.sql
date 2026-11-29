-- Actlog schema v5 · 学习五表（learning_category / learning_material / learning_section / learning_plan / learning_session）
--
-- 来源：packages/core_db/lib/src/tables.dart v5 章节，实测自 sqlite_master（空库 openInMemoryActLogDatabase()）。
-- 取证：reports/b32-w1-report.md §3（11 个实体 = 5 表 + 6 索引），控制器落盘。
-- 口径：① 五表无正文列（content/body）——学习模块是进度追踪器，正文留在源文件；
--       ② 不建硬外键（category_id / material_id / plan_id / section_id 均为裸 TEXT NOT NULL）；
--       ③ 无同步列（无 deleted_at / origin_device_id / rev），本批不进 oplog syncedTables 白名单。
-- 注意：docs/schema_v1.sql 保持 FROZEN，未被本次变更触碰。
-- 版本口径：学习五表落在 v5（v4 槽位已被 project_milestone.start_date 占用）。

CREATE TABLE "learning_category" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "sort_order" INTEGER NOT NULL DEFAULT 0, "archived" INTEGER NOT NULL DEFAULT 0, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"), CONSTRAINT learning_category_name_unique UNIQUE (name));

CREATE TABLE "learning_material" ("id" TEXT NOT NULL, "category_id" TEXT NOT NULL, "title" TEXT NOT NULL, "source" TEXT NULL, "summary" TEXT NULL, "total_minutes" INTEGER NOT NULL DEFAULT 0, "archived" INTEGER NOT NULL DEFAULT 0, "sort_order" INTEGER NOT NULL DEFAULT 0, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"));

CREATE TABLE "learning_section" ("id" TEXT NOT NULL, "material_id" TEXT NOT NULL, "title" TEXT NOT NULL, "minutes" INTEGER NOT NULL, "sort_order" INTEGER NOT NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"), CONSTRAINT learning_section_minutes_check CHECK (minutes > 0));

CREATE TABLE "learning_plan" ("id" TEXT NOT NULL, "material_id" TEXT NOT NULL, "weekday_mask" INTEGER NOT NULL, "daily_minutes" INTEGER NOT NULL, "start_day" TEXT NOT NULL, "status" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"), CONSTRAINT learning_plan_weekday_mask_check CHECK (weekday_mask BETWEEN 1 AND 127), CONSTRAINT learning_plan_status_check CHECK (status IN ('active','paused','done','archived')));

CREATE TABLE "learning_session" ("id" TEXT NOT NULL, "plan_id" TEXT NOT NULL, "day" TEXT NOT NULL, "section_id" TEXT NOT NULL, "minutes" INTEGER NOT NULL, "sort_order" INTEGER NOT NULL, "status" TEXT NOT NULL, "completed_at" INTEGER NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("id"), CONSTRAINT learning_session_status_check CHECK (status IN ('planned','done','skipped')), CONSTRAINT learning_session_slot_unique UNIQUE (plan_id, day, section_id));

CREATE INDEX idx_learning_category_sort ON learning_category (sort_order, name);
CREATE INDEX idx_learning_material_category ON learning_material (category_id, sort_order);
CREATE INDEX idx_learning_section_material ON learning_section (material_id, sort_order);
CREATE INDEX idx_learning_plan_status ON learning_plan (status, material_id);
CREATE INDEX idx_learning_session_plan_day ON learning_session (plan_id, day);
CREATE INDEX idx_learning_session_day_status ON learning_session (day, status);
