/*
  # Fix User Creation Trigger
  
  ## Overview
  Melhora o trigger de criação de usuário para garantir que:
  1. O perfil seja criado corretamente
  2. As categorias padrão sejam criadas
  3. A conta padrão seja criada
  4. Erros sejam tratados adequadamente
  
  ## Problemas Corrigidos
  - Adiciona tratamento de erros no trigger
  - Garante que as inserções funcionem mesmo com RLS ativo
  - Adiciona verificações para evitar duplicatas
*/

-- Função melhorada para criar categorias padrão com tratamento de erros
CREATE OR REPLACE FUNCTION create_default_categories(user_id uuid)
RETURNS void AS $$
BEGIN
  -- Verificar se o usuário já tem categorias
  IF EXISTS (SELECT 1 FROM categories WHERE categories.user_id = create_default_categories.user_id) THEN
    RETURN;
  END IF;

  BEGIN
    -- Inserir categorias de receita padrão
    INSERT INTO categories (user_id, name, type, icon, color) VALUES
      (user_id, 'Salário', 'income', 'briefcase', '#10B981'),
      (user_id, 'Freelance', 'income', 'laptop', '#3B82F6'),
      (user_id, 'Investimentos', 'income', 'trending-up', '#8B5CF6'),
      (user_id, 'Outros', 'income', 'circle', '#6B7280');

    -- Inserir categorias de despesa padrão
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
  EXCEPTION
    WHEN OTHERS THEN
      -- Log do erro mas não interrompe o processo
      RAISE WARNING 'Erro ao criar categorias padrão para usuário %: %', user_id, SQLERRM;
  END;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Função melhorada para criar conta padrão
CREATE OR REPLACE FUNCTION create_default_account(user_id uuid)
RETURNS void AS $$
BEGIN
  -- Verificar se o usuário já tem uma conta
  IF EXISTS (SELECT 1 FROM accounts WHERE accounts.user_id = create_default_account.user_id) THEN
    RETURN;
  END IF;

  BEGIN
    -- Criar conta padrão
    INSERT INTO accounts (user_id, name, type, balance, currency)
    VALUES (user_id, 'Conta Corrente', 'checking', 0, 'BRL');
  EXCEPTION
    WHEN OTHERS THEN
      -- Log do erro mas não interrompe o processo
      RAISE WARNING 'Erro ao criar conta padrão para usuário %: %', user_id, SQLERRM;
  END;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Função principal melhorada com tratamento de erros
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  -- Criar perfil
  BEGIN
    INSERT INTO profiles (id, name, currency)
    VALUES (
      NEW.id, 
      COALESCE(NEW.raw_user_meta_data->>'name', ''), 
      'BRL'
    )
    ON CONFLICT (id) DO NOTHING;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'Erro ao criar perfil para usuário %: %', NEW.id, SQLERRM;
  END;
  
  -- Criar categorias padrão
  PERFORM create_default_categories(NEW.id);
  
  -- Criar conta padrão
  PERFORM create_default_account(NEW.id);
  
  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    -- Log do erro mas permite que o usuário seja criado
    RAISE WARNING 'Erro no trigger handle_new_user para usuário %: %', NEW.id, SQLERRM;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Recriar o trigger
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION handle_new_user();

