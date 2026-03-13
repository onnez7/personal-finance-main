import React, {
  createContext,
  useContext,
  useEffect,
  useState,
  ReactNode,
} from 'react';
import { Session, User } from '@supabase/supabase-js';
import { supabase } from '@/lib/supabase';

interface AuthContextType {
  session: Session | null;
  user: User | null;
  loading: boolean;
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string, name: string) => Promise<void>;
  signOut: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<Session | null>(null);
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    supabase.auth.getSession().then(({ data: { session } }) => {
      setSession(session);
      setUser(session?.user ?? null);
      setLoading(false);
    });

    const { data: { subscription } } = supabase.auth.onAuthStateChange(
      (async () => {
        const {
          data: { session },
        } = await supabase.auth.getSession();
        setSession(session);
        setUser(session?.user ?? null);
        setLoading(false);
      })
    );

    return () => subscription.unsubscribe();
  }, []);

  const signIn = async (email: string, password: string) => {
    const { error } = await supabase.auth.signInWithPassword({
      email,
      password,
    });
    if (error) throw error;
  };

  const signUp = async (email: string, password: string, name: string) => {
    const { data, error } = await supabase.auth.signUp({
      email,
      password,
      options: {
        data: {
          name,
        },
        emailRedirectTo: undefined, // Não redirecionar, usar confirmação automática se configurado
      },
    });
    
    if (error) {
      console.error('Erro no signup:', error);
      throw error;
    }
    
    // Se o usuário foi criado, garantir que o perfil existe
    // (fallback caso o trigger falhe ou demore)
    if (data.user) {
      // Aguardar um pouco para o trigger executar
      await new Promise(resolve => setTimeout(resolve, 500));
      
      try {
        // Verificar se o perfil já existe (pode ter sido criado pelo trigger)
        const { data: profile, error: profileError } = await supabase
          .from('profiles')
          .select('id')
          .eq('id', data.user.id)
          .maybeSingle();
        
        // Se não existe, tentar criar manualmente (fallback)
        if (!profile) {
          const { error: insertError } = await supabase
            .from('profiles')
            .insert({
              id: data.user.id,
              name: name || '',
              currency: 'BRL',
            });
          
          if (insertError) {
            console.error('Erro ao criar perfil (fallback):', insertError);
            // Não lançar erro aqui, pois o trigger pode criar depois
          } else {
            console.log('Perfil criado manualmente (fallback)');
          }
        }
      } catch (err) {
        console.error('Erro ao verificar/criar perfil:', err);
        // Não lançar erro, apenas logar - o trigger pode criar depois
      }
    }
    
    // Se o email precisa ser confirmado, informar o usuário
    if (data.user && !data.session) {
      console.log('Email de confirmação pode ser necessário');
    }
  };

  const signOut = async () => {
    const { error } = await supabase.auth.signOut();
    if (error) throw error;
  };

  return (
    <AuthContext.Provider
      value={{ session, user, loading, signIn, signUp, signOut }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (context === undefined) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
}
