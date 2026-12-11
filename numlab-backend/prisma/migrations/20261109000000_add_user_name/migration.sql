-- Optional display metadata; existing users keep a NULL name.
ALTER TABLE "users" ADD COLUMN "name" VARCHAR(100);
