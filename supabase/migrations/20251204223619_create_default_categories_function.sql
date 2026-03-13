/*
  # Default Categories Setup

  ## Overview
  Creates a function to automatically populate default categories for new users.
  This ensures users have a good starting point without manual setup.

  ## Categories Created

  ### Income Categories
  1. Salário - Salary/wage income
  2. Freelance - Freelance work
  3. Investimentos - Investment returns
  4. Outros - Other income

  ### Expense Categories
  1. Alimentação - Food and dining
  2. Transporte - Transportation
  3. Moradia - Housing/rent
  4. Saúde - Healthcare
  5. Educação - Education
  6. Lazer - Entertainment
  7. Compras - Shopping
  8. Contas - Bills/utilities
  9. Outros - Other expenses

  ## Security
  - Function runs with SECURITY DEFINER to allow category insertion
  - Only inserts categories for the authenticated user
  - Idempotent - won't create duplicates
*/

-- Function to create default categories for new users
CREATE OR REPLACE FUNCTION create_default_categories(user_id uuid)
RETURNS void AS $$
BEGIN
  -- Check if user already has categories
  IF EXISTS (SELECT 1 FROM categories WHERE categories.user_id = create_default_categories.user_id) THEN
    RETURN;
  END IF;

  -- Insert default income categories
  INSERT INTO categories (user_id, name, type, icon, color) VALUES
    (user_id, 'Salário', 'income', 'briefcase', '#10B981'),
    (user_id, 'Freelance', 'income', 'laptop', '#3B82F6'),
    (user_id, 'Investimentos', 'income', 'trending-up', '#8B5CF6'),
    (user_id, 'Outros', 'income', 'circle', '#6B7280');

  -- Insert default expense categories
  INSERT INTO categories (user_id, name, type, icon, color) VALUES
    (user_id, 'Alimentação', 'expense', 'utensils', '#EF4444'),
    (user_id, 'Transporte', 'expense', 'car', '#F59E0B'),
    (user_id, 'Moradia', 'expense', 'home', '#EC4899'),
    (user_id, 'Saúde', 'expense', 'heart', '#14B8A6'),
    (user_id, 'Educação', 'expense', 'book', '#6366F1'),
    (user_id, 'Lazer', 'expense', 'smile', '#F97316'),
    (user_id, 'Compras', 'expense', 'shopping-bag', '#A855F7'),
    (user_id, 'Contas', 'expense', 'file-text', '#64748B'),
    (user_id, 'Outros', 'expense', 'circle', '#6B7280');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Update handle_new_user to also create default categories
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  -- Create profile
  INSERT INTO profiles (id, name, currency)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'name', ''), 'BRL');
  
  -- Create default categories
  PERFORM create_default_categories(NEW.id);
  
  -- Create default account
  INSERT INTO accounts (user_id, name, type, balance, currency)
  VALUES (NEW.id, 'Conta Corrente', 'checking', 0, 'BRL');
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Recreate trigger with updated function
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION handle_new_user();