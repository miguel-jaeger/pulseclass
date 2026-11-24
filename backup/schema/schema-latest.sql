-- Database Export
-- Generated on: 2026-11-24T11:11:18.140Z
-- Format: SQL
-- Include Data: false
-- Row Limit: 1000 rows per table

-- Table: comment_replies
CREATE TABLE IF NOT EXISTS comment_replies (id uuid NOT NULL DEFAULT gen_random_uuid(), rating_id uuid NOT NULL, user_id uuid NOT NULL, content text NOT NULL, created_at timestamptz DEFAULT now(), reply_type text NOT NULL DEFAULT 'comment'::text);

-- Indexes for table: comment_replies
CREATE INDEX idx_comment_replies_rating_id ON public.comment_replies USING btree (rating_id);

-- Foreign key constraints for table: comment_replies
ALTER TABLE comment_replies ADD CONSTRAINT comment_replies_rating_id_fkey FOREIGN KEY (rating_id) REFERENCES ratings (id) ON DELETE CASCADE;
ALTER TABLE comment_replies ADD CONSTRAINT comment_replies_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: comment_replies
ALTER TABLE comment_replies ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: comment_replies
CREATE POLICY "Course members can insert replies" ON comment_replies FOR INSERT TO public WITH CHECK (((auth.uid() = user_id) AND (EXISTS ( SELECT 1
   FROM ((ratings r
     JOIN sessions s ON ((s.id = r.session_id)))
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((r.id = comment_replies.rating_id) AND (cm.user_id = auth.uid()))))));
CREATE POLICY "Course members can view replies" ON comment_replies FOR SELECT TO public USING (((EXISTS ( SELECT 1
   FROM ((ratings r
     JOIN sessions s ON ((s.id = r.session_id)))
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((r.id = comment_replies.rating_id) AND (cm.user_id = auth.uid())))) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text, 'coordinator'::text]))));
CREATE POLICY "Users can delete replies" ON comment_replies FOR DELETE TO public USING (((auth.uid() = user_id) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text]))));
CREATE POLICY "Users can update replies" ON comment_replies FOR UPDATE TO public USING (((auth.uid() = user_id) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text]))));
CREATE POLICY course_members_can_insert_replies ON comment_replies FOR INSERT TO public WITH CHECK (((auth.uid() = user_id) AND ((EXISTS ( SELECT 1
   FROM ((ratings r
     JOIN sessions s ON ((s.id = r.session_id)))
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((r.id = comment_replies.rating_id) AND (cm.user_id = auth.uid())))) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text])))));

-- Table: comment_stars
CREATE TABLE IF NOT EXISTS comment_stars (id uuid NOT NULL DEFAULT gen_random_uuid(), rating_id uuid NOT NULL, student_id uuid NOT NULL, created_at timestamptz DEFAULT now(), kind text NOT NULL DEFAULT 'comment'::text);

-- Indexes for table: comment_stars
CREATE UNIQUE INDEX comment_stars_target_key ON public.comment_stars USING btree (rating_id, student_id, kind);

-- Foreign key constraints for table: comment_stars
ALTER TABLE comment_stars ADD CONSTRAINT comment_stars_rating_id_fkey FOREIGN KEY (rating_id) REFERENCES ratings (id) ON DELETE CASCADE;
ALTER TABLE comment_stars ADD CONSTRAINT comment_stars_student_id_fkey FOREIGN KEY (student_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: comment_stars
ALTER TABLE comment_stars ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: comment_stars
CREATE POLICY "Students can delete own star" ON comment_stars FOR DELETE TO public USING ((auth.uid() = student_id));
CREATE POLICY "Students can insert own star" ON comment_stars FOR INSERT TO public WITH CHECK ((auth.uid() = student_id));
CREATE POLICY "Users can view stars for accessible ratings" ON comment_stars FOR SELECT TO public USING (((EXISTS ( SELECT 1
   FROM ((ratings r
     JOIN sessions s ON ((s.id = r.session_id)))
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((r.id = comment_stars.rating_id) AND (cm.user_id = auth.uid())))) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text, 'coordinator'::text]))));

-- Table: course_members
CREATE TABLE IF NOT EXISTS course_members (id uuid NOT NULL DEFAULT gen_random_uuid(), course_id uuid NOT NULL, user_id uuid NOT NULL, created_at timestamptz DEFAULT now());

-- Indexes for table: course_members
CREATE UNIQUE INDEX course_members_course_id_user_id_key ON public.course_members USING btree (course_id, user_id);

-- Foreign key constraints for table: course_members
ALTER TABLE course_members ADD CONSTRAINT course_members_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses (id) ON DELETE CASCADE;
ALTER TABLE course_members ADD CONSTRAINT course_members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: course_members
ALTER TABLE course_members ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: course_members
CREATE POLICY "Admin and teachers can add course members" ON course_members FOR INSERT TO public WITH CHECK (((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'coordinator'::text])) OR (EXISTS ( SELECT 1
   FROM courses
  WHERE ((courses.id = course_members.course_id) AND (courses.created_by = auth.uid()))))));
CREATE POLICY "Admin and teachers can remove course members" ON course_members FOR DELETE TO public USING (((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'coordinator'::text])) OR (EXISTS ( SELECT 1
   FROM courses
  WHERE ((courses.id = course_members.course_id) AND (courses.created_by = auth.uid()))))));
CREATE POLICY "Anyone can view course members" ON course_members FOR SELECT TO public USING (true);

-- Triggers for table: course_members
CREATE TRIGGER on_member_insert_delete AFTER INSERT ON course_members FOR EACH ROW EXECUTE FUNCTION update_course_member_count();
CREATE TRIGGER on_member_insert_delete AFTER DELETE ON course_members FOR EACH ROW EXECUTE FUNCTION update_course_member_count();

-- Table: course_rating_stats
CREATE TABLE IF NOT EXISTS course_rating_stats (course_id uuid NOT NULL, rating_count integer NOT NULL DEFAULT 0, avg_score numeric NOT NULL DEFAULT 0, updated_at timestamptz DEFAULT now());

-- Foreign key constraints for table: course_rating_stats
ALTER TABLE course_rating_stats ADD CONSTRAINT course_rating_stats_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses (id) ON DELETE CASCADE;

-- RLS enabled for table: course_rating_stats
ALTER TABLE course_rating_stats ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: course_rating_stats
CREATE POLICY course_rating_stats_system ON course_rating_stats FOR ALL TO public USING (true);
CREATE POLICY course_rating_stats_view ON course_rating_stats FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));

-- Table: course_stats
CREATE TABLE IF NOT EXISTS course_stats (course_id uuid NOT NULL, session_count integer NOT NULL DEFAULT 0, member_count integer NOT NULL DEFAULT 0, updated_at timestamptz DEFAULT now());

-- Foreign key constraints for table: course_stats
ALTER TABLE course_stats ADD CONSTRAINT course_stats_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses (id) ON DELETE CASCADE;

-- RLS enabled for table: course_stats
ALTER TABLE course_stats ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: course_stats
CREATE POLICY "Authenticated users can view course stats" ON course_stats FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
CREATE POLICY "System can manage course stats" ON course_stats FOR ALL TO public USING (true);

-- Table: courses
CREATE TABLE IF NOT EXISTS courses (id uuid NOT NULL DEFAULT gen_random_uuid(), name text NOT NULL, description text, created_by uuid, created_at timestamptz DEFAULT now(), is_active boolean NOT NULL DEFAULT true);

-- Foreign key constraints for table: courses
ALTER TABLE courses ADD CONSTRAINT courses_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users (id) ON DELETE SET NULL;

-- RLS enabled for table: courses
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: courses
CREATE POLICY "Admin and teachers can create courses" ON courses FOR INSERT TO public WITH CHECK ((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text, 'coordinator'::text])));
CREATE POLICY "Admin can delete courses" ON courses FOR DELETE TO public USING ((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'coordinator'::text])));
CREATE POLICY "Admin can update courses" ON courses FOR UPDATE TO public USING ((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'coordinator'::text])));
CREATE POLICY "Anyone can view courses" ON courses FOR SELECT TO public USING (true);

-- Table: help_comment_replies
CREATE TABLE IF NOT EXISTS help_comment_replies (id uuid NOT NULL DEFAULT gen_random_uuid(), comment_id uuid NOT NULL, user_id uuid NOT NULL, content text NOT NULL, created_at timestamptz DEFAULT now(), updated_at timestamptz DEFAULT now());

-- Indexes for table: help_comment_replies
CREATE INDEX idx_help_comment_replies_comment_id ON public.help_comment_replies USING btree (comment_id);

-- Foreign key constraints for table: help_comment_replies
ALTER TABLE help_comment_replies ADD CONSTRAINT help_comment_replies_comment_id_fkey FOREIGN KEY (comment_id) REFERENCES help_comments (id) ON DELETE CASCADE;
ALTER TABLE help_comment_replies ADD CONSTRAINT help_comment_replies_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: help_comment_replies
ALTER TABLE help_comment_replies ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: help_comment_replies
CREATE POLICY "Admin can delete any reply" ON help_comment_replies FOR DELETE TO public USING ((get_user_role(auth.uid()) = 'admin'::text));
CREATE POLICY "Admin can update any reply" ON help_comment_replies FOR UPDATE TO public USING ((get_user_role(auth.uid()) = 'admin'::text));
CREATE POLICY "Authenticated users can insert own reply" ON help_comment_replies FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Authenticated users can view replies" ON help_comment_replies FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
CREATE POLICY "Users can delete own replies" ON help_comment_replies FOR DELETE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can update own replies" ON help_comment_replies FOR UPDATE TO public USING ((auth.uid() = user_id));

-- Table: help_comments
CREATE TABLE IF NOT EXISTS help_comments (id uuid NOT NULL DEFAULT gen_random_uuid(), video_id uuid NOT NULL, user_id uuid NOT NULL, content text NOT NULL, created_at timestamptz DEFAULT now(), updated_at timestamptz DEFAULT now());

-- Indexes for table: help_comments
CREATE INDEX idx_help_comments_video_id ON public.help_comments USING btree (video_id);

-- Foreign key constraints for table: help_comments
ALTER TABLE help_comments ADD CONSTRAINT help_comments_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;
ALTER TABLE help_comments ADD CONSTRAINT help_comments_video_id_fkey FOREIGN KEY (video_id) REFERENCES help_videos (id) ON DELETE CASCADE;

-- RLS enabled for table: help_comments
ALTER TABLE help_comments ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: help_comments
CREATE POLICY "Admin can delete any help comment" ON help_comments FOR DELETE TO public USING ((get_user_role(auth.uid()) = 'admin'::text));
CREATE POLICY "Admin can update any help comment" ON help_comments FOR UPDATE TO public USING ((get_user_role(auth.uid()) = 'admin'::text));
CREATE POLICY "Authenticated users can insert own help comment" ON help_comments FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Authenticated users can view help comments" ON help_comments FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
CREATE POLICY "Users can delete own help comments" ON help_comments FOR DELETE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can update own help comments" ON help_comments FOR UPDATE TO public USING ((auth.uid() = user_id));

-- Table: help_likes
CREATE TABLE IF NOT EXISTS help_likes (id uuid NOT NULL DEFAULT gen_random_uuid(), user_id uuid NOT NULL, target_type text NOT NULL, target_id uuid NOT NULL, value smallint NOT NULL, created_at timestamptz DEFAULT now());

-- Indexes for table: help_likes
CREATE UNIQUE INDEX help_likes_user_id_target_type_target_id_key ON public.help_likes USING btree (user_id, target_type, target_id);
CREATE INDEX idx_help_likes_target ON public.help_likes USING btree (target_type, target_id);

-- Foreign key constraints for table: help_likes
ALTER TABLE help_likes ADD CONSTRAINT help_likes_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: help_likes
ALTER TABLE help_likes ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: help_likes
CREATE POLICY "Authenticated users can view likes" ON help_likes FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
CREATE POLICY "Users can delete own like" ON help_likes FOR DELETE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can insert own like" ON help_likes FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can update own like" ON help_likes FOR UPDATE TO public USING ((auth.uid() = user_id));

-- Table: help_video_stats
CREATE TABLE IF NOT EXISTS help_video_stats (category text NOT NULL, video_count integer NOT NULL DEFAULT 0, updated_at timestamptz DEFAULT now());

-- RLS enabled for table: help_video_stats
ALTER TABLE help_video_stats ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: help_video_stats
CREATE POLICY help_video_stats_system ON help_video_stats FOR ALL TO public USING (true);
CREATE POLICY help_video_stats_view ON help_video_stats FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));

-- Table: help_videos
CREATE TABLE IF NOT EXISTS help_videos (id uuid NOT NULL DEFAULT gen_random_uuid(), title text NOT NULL, description text, youtube_code text NOT NULL, created_by uuid, created_at timestamptz DEFAULT now(), updated_at timestamptz DEFAULT now(), category text NOT NULL DEFAULT 'platform'::text, sort_order integer NOT NULL DEFAULT 0);

-- Indexes for table: help_videos
CREATE INDEX idx_help_videos_category ON public.help_videos USING btree (category);
CREATE INDEX idx_help_videos_sort_order ON public.help_videos USING btree (sort_order);

-- Foreign key constraints for table: help_videos
ALTER TABLE help_videos ADD CONSTRAINT help_videos_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users (id) ON DELETE SET NULL;

-- RLS enabled for table: help_videos
ALTER TABLE help_videos ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: help_videos
CREATE POLICY "Admins and educators can delete help videos" ON help_videos FOR DELETE TO public USING (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = ANY (ARRAY['coordinator'::text, 'teacher'::text])) AND (category = 'course'::text))));
CREATE POLICY "Admins and educators can insert help videos" ON help_videos FOR INSERT TO public WITH CHECK (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = ANY (ARRAY['coordinator'::text, 'teacher'::text])) AND (category = 'course'::text))));
CREATE POLICY "Admins and educators can update help videos" ON help_videos FOR UPDATE TO public USING (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = ANY (ARRAY['coordinator'::text, 'teacher'::text])) AND (category = 'course'::text)))) WITH CHECK (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = ANY (ARRAY['coordinator'::text, 'teacher'::text])) AND (category = 'course'::text))));
CREATE POLICY "Authenticated users can view help videos" ON help_videos FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));

-- Triggers for table: help_videos
CREATE TRIGGER on_help_video_stats_change AFTER INSERT ON help_videos FOR EACH ROW EXECUTE FUNCTION update_help_video_stats();
CREATE TRIGGER on_help_video_stats_change AFTER DELETE ON help_videos FOR EACH ROW EXECUTE FUNCTION update_help_video_stats();
CREATE TRIGGER on_help_video_stats_change AFTER UPDATE ON help_videos FOR EACH ROW EXECUTE FUNCTION update_help_video_stats();

-- Table: keepalive_runs
CREATE TABLE IF NOT EXISTS keepalive_runs (id uuid NOT NULL DEFAULT gen_random_uuid(), source text NOT NULL DEFAULT 'external'::text, status text NOT NULL, http_status integer, message text, duration_ms integer NOT NULL DEFAULT 0, created_at timestamptz NOT NULL DEFAULT now());

-- Indexes for table: keepalive_runs
CREATE INDEX keepalive_runs_created_at_idx ON public.keepalive_runs USING btree (created_at DESC);

-- RLS enabled for table: keepalive_runs
ALTER TABLE keepalive_runs ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: keepalive_runs
CREATE POLICY "Admins can view keepalive runs" ON keepalive_runs FOR SELECT TO public USING ((get_user_role(auth.uid()) = 'admin'::text));

-- Table: profiles
CREATE TABLE IF NOT EXISTS profiles (id uuid NOT NULL DEFAULT gen_random_uuid(), user_id uuid NOT NULL, name text NOT NULL, role text NOT NULL DEFAULT 'student'::text, created_at timestamptz DEFAULT now(), email text, avatar_url text, theme text DEFAULT 'light'::text);

-- Indexes for table: profiles
CREATE UNIQUE INDEX profiles_user_id_key ON public.profiles USING btree (user_id);

-- Foreign key constraints for table: profiles
ALTER TABLE profiles ADD CONSTRAINT profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: profiles
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: profiles
CREATE POLICY "Admin can delete profiles" ON profiles FOR DELETE TO public USING (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = 'coordinator'::text) AND (role = ANY (ARRAY['teacher'::text, 'coordinator'::text, 'student'::text])))));
CREATE POLICY "Admin can insert profiles" ON profiles FOR INSERT TO public WITH CHECK (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = 'coordinator'::text) AND (role = ANY (ARRAY['teacher'::text, 'coordinator'::text, 'student'::text])))));
CREATE POLICY "Admin can update profiles" ON profiles FOR UPDATE TO public USING (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = 'coordinator'::text) AND (role = ANY (ARRAY['teacher'::text, 'coordinator'::text, 'student'::text]))))) WITH CHECK (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = 'coordinator'::text) AND (role = ANY (ARRAY['teacher'::text, 'coordinator'::text, 'student'::text])))));
CREATE POLICY "Anyone can view profiles" ON profiles FOR SELECT TO public USING (true);
CREATE POLICY "Users can update own profile" ON profiles FOR UPDATE TO public USING ((auth.uid() = user_id));

-- Table: rating_votes
CREATE TABLE IF NOT EXISTS rating_votes (id uuid NOT NULL DEFAULT gen_random_uuid(), rating_id uuid NOT NULL, user_id uuid NOT NULL, vote_type text NOT NULL, created_at timestamptz DEFAULT now(), kind text NOT NULL DEFAULT 'comment'::text);

-- Indexes for table: rating_votes
CREATE INDEX idx_rating_votes_rating_id ON public.rating_votes USING btree (rating_id);
CREATE INDEX idx_rating_votes_user_id ON public.rating_votes USING btree (user_id);
CREATE UNIQUE INDEX rating_votes_target_key ON public.rating_votes USING btree (rating_id, user_id, kind);

-- Foreign key constraints for table: rating_votes
ALTER TABLE rating_votes ADD CONSTRAINT rating_votes_rating_id_fkey FOREIGN KEY (rating_id) REFERENCES ratings (id) ON DELETE CASCADE;
ALTER TABLE rating_votes ADD CONSTRAINT rating_votes_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: rating_votes
ALTER TABLE rating_votes ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: rating_votes
CREATE POLICY "Users can delete own vote" ON rating_votes FOR DELETE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can insert own vote" ON rating_votes FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can update own vote" ON rating_votes FOR UPDATE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can view votes for accessible ratings" ON rating_votes FOR SELECT TO public USING (((EXISTS ( SELECT 1
   FROM ((ratings r
     JOIN sessions s ON ((s.id = r.session_id)))
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((r.id = rating_votes.rating_id) AND (cm.user_id = auth.uid())))) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text]))));

-- Table: ratings
CREATE TABLE IF NOT EXISTS ratings (id uuid NOT NULL DEFAULT gen_random_uuid(), session_id uuid NOT NULL, student_id uuid NOT NULL, score integer NOT NULL, comment text, suggestion text, created_at timestamptz DEFAULT now());

-- Indexes for table: ratings
CREATE UNIQUE INDEX ratings_session_id_student_id_key ON public.ratings USING btree (session_id, student_id);

-- Foreign key constraints for table: ratings
ALTER TABLE ratings ADD CONSTRAINT ratings_session_id_fkey FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE CASCADE;
ALTER TABLE ratings ADD CONSTRAINT ratings_student_id_fkey FOREIGN KEY (student_id) REFERENCES auth.users (id) ON DELETE CASCADE;

-- RLS enabled for table: ratings
ALTER TABLE ratings ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: ratings
CREATE POLICY "Students can insert own rating" ON ratings FOR INSERT TO public WITH CHECK (((auth.uid() = student_id) AND ((get_user_role(auth.uid()) = 'admin'::text) OR (EXISTS ( SELECT 1
   FROM (sessions s
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((s.id = ratings.session_id) AND (cm.user_id = auth.uid())))))));
CREATE POLICY "Users can delete ratings" ON ratings FOR DELETE TO public USING (((auth.uid() = student_id) OR ((get_user_role(auth.uid()) = 'teacher'::text) AND (EXISTS ( SELECT 1
   FROM (sessions s
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((s.id = ratings.session_id) AND (cm.user_id = auth.uid()))))) OR (get_user_role(auth.uid()) = 'admin'::text)));
CREATE POLICY "Users can update ratings" ON ratings FOR UPDATE TO public USING (((auth.uid() = student_id) OR ((get_user_role(auth.uid()) = 'teacher'::text) AND (EXISTS ( SELECT 1
   FROM (sessions s
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((s.id = ratings.session_id) AND (cm.user_id = auth.uid()))))) OR (get_user_role(auth.uid()) = 'admin'::text)));
CREATE POLICY "Users can view ratings for accessible sessions" ON ratings FOR SELECT TO public USING (((EXISTS ( SELECT 1
   FROM (sessions s
     JOIN course_members cm ON ((cm.course_id = s.course_id)))
  WHERE ((s.id = ratings.session_id) AND (cm.user_id = auth.uid())))) OR (get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text, 'coordinator'::text]))));

-- Triggers for table: ratings
CREATE TRIGGER on_rating_course_stats_change AFTER INSERT ON ratings FOR EACH ROW EXECUTE FUNCTION update_course_rating_stats();
CREATE TRIGGER on_rating_course_stats_change AFTER DELETE ON ratings FOR EACH ROW EXECUTE FUNCTION update_course_rating_stats();
CREATE TRIGGER on_rating_course_stats_change AFTER UPDATE ON ratings FOR EACH ROW EXECUTE FUNCTION update_course_rating_stats();
CREATE TRIGGER on_rating_statistics_change AFTER INSERT ON ratings FOR EACH ROW EXECUTE FUNCTION update_statistics_on_rating_change();
CREATE TRIGGER on_rating_statistics_change AFTER DELETE ON ratings FOR EACH ROW EXECUTE FUNCTION update_statistics_on_rating_change();
CREATE TRIGGER on_rating_statistics_change AFTER UPDATE ON ratings FOR EACH ROW EXECUTE FUNCTION update_statistics_on_rating_change();

-- Table: sessions
CREATE TABLE IF NOT EXISTS sessions (id uuid NOT NULL DEFAULT gen_random_uuid(), course_id uuid NOT NULL, title text NOT NULL, date date NOT NULL, created_by uuid, created_at timestamptz DEFAULT now());

-- Foreign key constraints for table: sessions
ALTER TABLE sessions ADD CONSTRAINT sessions_course_id_fkey FOREIGN KEY (course_id) REFERENCES courses (id) ON DELETE CASCADE;
ALTER TABLE sessions ADD CONSTRAINT sessions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users (id) ON DELETE SET NULL;

-- RLS enabled for table: sessions
ALTER TABLE sessions ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: sessions
CREATE POLICY "Admin and teachers can create sessions" ON sessions FOR INSERT TO public WITH CHECK ((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'teacher'::text, 'coordinator'::text])));
CREATE POLICY "Admin and teachers can delete sessions" ON sessions FOR DELETE TO public USING (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = 'teacher'::text) AND ((created_by = auth.uid()) OR (EXISTS ( SELECT 1
   FROM courses
  WHERE ((courses.id = sessions.course_id) AND (courses.created_by = auth.uid())))) OR (EXISTS ( SELECT 1
   FROM course_members
  WHERE ((course_members.course_id = sessions.course_id) AND (course_members.user_id = auth.uid()))))))));
CREATE POLICY "Admin and teachers can update sessions" ON sessions FOR UPDATE TO public USING (((get_user_role(auth.uid()) = 'admin'::text) OR ((get_user_role(auth.uid()) = 'teacher'::text) AND ((created_by = auth.uid()) OR (EXISTS ( SELECT 1
   FROM courses
  WHERE ((courses.id = sessions.course_id) AND (courses.created_by = auth.uid())))) OR (EXISTS ( SELECT 1
   FROM course_members
  WHERE ((course_members.course_id = sessions.course_id) AND (course_members.user_id = auth.uid()))))))));
CREATE POLICY "Admin can delete sessions" ON sessions FOR DELETE TO public USING ((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'coordinator'::text])));
CREATE POLICY "Admin can update sessions" ON sessions FOR UPDATE TO public USING ((get_user_role(auth.uid()) = ANY (ARRAY['admin'::text, 'coordinator'::text])));
CREATE POLICY "Anyone can view sessions" ON sessions FOR SELECT TO public USING (true);

-- Triggers for table: sessions
CREATE TRIGGER on_session_course_change_course_rating_stats AFTER UPDATE ON sessions FOR EACH ROW EXECUTE FUNCTION update_course_rating_stats_on_session_course_change();
CREATE TRIGGER on_session_delete_course_rating_stats AFTER DELETE ON sessions FOR EACH ROW EXECUTE FUNCTION update_course_rating_stats_on_session_delete();
CREATE TRIGGER on_session_insert_delete AFTER INSERT ON sessions FOR EACH ROW EXECUTE FUNCTION update_course_session_count();
CREATE TRIGGER on_session_insert_delete AFTER DELETE ON sessions FOR EACH ROW EXECUTE FUNCTION update_course_session_count();

-- Table: statistics_counts
CREATE TABLE IF NOT EXISTS statistics_counts (id uuid NOT NULL DEFAULT gen_random_uuid(), total_comments integer NOT NULL DEFAULT 0, total_suggestions integer NOT NULL DEFAULT 0, updated_at timestamptz DEFAULT now());

-- RLS enabled for table: statistics_counts
ALTER TABLE statistics_counts ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: statistics_counts
CREATE POLICY "Authenticated users can view statistics counts" ON statistics_counts FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
CREATE POLICY "System can manage statistics counts" ON statistics_counts FOR ALL TO public USING (true);

-- Table: suggestions
CREATE TABLE IF NOT EXISTS suggestions (id uuid NOT NULL DEFAULT gen_random_uuid(), user_id uuid NOT NULL, type text NOT NULL DEFAULT 'mejora'::text, description text NOT NULL, status text NOT NULL DEFAULT 'recibida'::text, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), images jsonb DEFAULT '[]'::jsonb, rejection_reason text, deleted_at timestamptz, deleted_by uuid);

-- Indexes for table: suggestions
CREATE INDEX suggestions_deleted_at_idx ON public.suggestions USING btree (deleted_at);

-- Foreign key constraints for table: suggestions
ALTER TABLE suggestions ADD CONSTRAINT suggestions_deleted_by_fkey FOREIGN KEY (deleted_by) REFERENCES auth.users (id) ON DELETE SET NULL;
ALTER TABLE suggestions ADD CONSTRAINT suggestions_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles (user_id) ON DELETE CASCADE;

-- RLS enabled for table: suggestions
ALTER TABLE suggestions ENABLE ROW LEVEL SECURITY;

-- RLS policies for table: suggestions
CREATE POLICY "Admin can delete any suggestion" ON suggestions FOR DELETE TO public USING ((get_user_role(auth.uid()) = 'admin'::text));
CREATE POLICY "Admin can update any suggestion" ON suggestions FOR UPDATE TO public USING ((get_user_role(auth.uid()) = 'admin'::text));
CREATE POLICY "Authenticated users can create suggestions" ON suggestions FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Authenticated users can view suggestions" ON suggestions FOR SELECT TO public USING ((auth.role() = 'authenticated'::text));
CREATE POLICY "Users can delete own suggestions" ON suggestions FOR DELETE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can update own suggestions" ON suggestions FOR UPDATE TO public USING ((auth.uid() = user_id));
CREATE POLICY sugerencias_visibles ON suggestions FOR SELECT TO public USING (((deleted_at IS NULL) OR (get_user_role(auth.uid()) = 'admin'::text)));

-- Functions and Procedures
-- Function: admin_delete_user
CREATE OR REPLACE FUNCTION public.admin_delete_user(p_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
    BEGIN
      DELETE FROM auth.users WHERE id = p_user_id;
      DELETE FROM public.profiles WHERE user_id = p_user_id;
      DELETE FROM public.course_members WHERE user_id = p_user_id;
    END;
    $function$
;

-- Function: admin_update_user_password
CREATE OR REPLACE FUNCTION public.admin_update_user_password(p_user_id uuid, p_new_password text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
    BEGIN
      UPDATE auth.users
      SET password = crypt(p_new_password, gen_salt('bf')),
          updated_at = now()
      WHERE id = p_user_id;
      IF NOT FOUND THEN
        RAISE EXCEPTION 'User not found';
      END IF;
    END;
    $function$
;

-- Function: get_course_member_profiles
CREATE OR REPLACE FUNCTION public.get_course_member_profiles(cid uuid)
 RETURNS TABLE(user_id uuid, name text, email text, role text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT p.user_id, p.name, p.email, p.role
  FROM course_members cm
  JOIN profiles p ON p.user_id = cm.user_id
  WHERE cm.course_id = cid
  ORDER BY p.name;
$function$
;

-- Function: get_user_role
CREATE OR REPLACE FUNCTION public.get_user_role(uid uuid)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT role
  FROM profiles WHERE user_id = uid LIMIT 1
$function$
;

-- Function: handle_new_user
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  INSERT INTO profiles (user_id, name, email, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.profile->>'name', NEW.email),
    NEW.email,
    'student'
  );
  RETURN NEW;
END;
$function$
;

-- Function: init_statistics_counts
CREATE OR REPLACE FUNCTION public.init_statistics_counts()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  INSERT INTO statistics_counts (id, total_comments, total_suggestions, updated_at)
  SELECT
    '00000000-0000-0000-0000-000000000001'::uuid,
    COALESCE(c.cnt, 0),
    COALESCE(s.cnt, 0),
    now()
  FROM
    (SELECT COUNT(*) AS cnt FROM ratings WHERE comment IS NOT NULL AND comment <> '') c,
    (SELECT COUNT(*) AS cnt FROM ratings WHERE suggestion IS NOT NULL AND suggestion <> '') s
  ON CONFLICT (id) DO UPDATE SET
    total_comments = EXCLUDED.total_comments,
    total_suggestions = EXCLUDED.total_suggestions,
    updated_at = now();
END;
$function$
;

-- Function: is_course_member
CREATE OR REPLACE FUNCTION public.is_course_member(cid uuid, uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM course_members WHERE course_id = cid AND user_id = uid
  );
$function$
;

-- Function: is_session_course_member
CREATE OR REPLACE FUNCTION public.is_session_course_member(sid uuid, uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM sessions s
    JOIN course_members cm ON cm.course_id = s.course_id
    WHERE s.id = sid AND cm.user_id = uid
  );
$function$
;

-- Function: recalc_course_rating_stats
CREATE OR REPLACE FUNCTION public.recalc_course_rating_stats(p_course_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN IF p_course_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.courses WHERE id = p_course_id) THEN RETURN; END IF; INSERT INTO public.course_rating_stats (course_id, rating_count, avg_score, updated_at) SELECT p_course_id, count(r.id), COALESCE(round(avg(r.score), 2), 0), now() FROM public.sessions s LEFT JOIN public.ratings r ON r.session_id = s.id WHERE s.course_id = p_course_id ON CONFLICT (course_id) DO UPDATE SET rating_count = EXCLUDED.rating_count, avg_score = EXCLUDED.avg_score, updated_at = now(); END; $function$
;

-- Function: update_course_member_count
CREATE OR REPLACE FUNCTION public.update_course_member_count()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO course_stats (course_id, session_count, member_count, updated_at)
    VALUES (NEW.course_id, 0, 1, now())
    ON CONFLICT (course_id) DO UPDATE SET
      member_count = course_stats.member_count + 1,
      updated_at = now();
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE course_stats SET
      member_count = GREATEST(member_count - 1, 0),
      updated_at = now()
    WHERE course_id = OLD.course_id;
    RETURN OLD;
  END IF;
END;
$function$
;

-- Function: update_course_rating_stats
CREATE OR REPLACE FUNCTION public.update_course_rating_stats()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ DECLARE v_old_course_id uuid; v_new_course_id uuid; BEGIN IF TG_OP IN ('UPDATE', 'DELETE') THEN SELECT s.course_id INTO v_old_course_id FROM public.sessions s WHERE s.id = OLD.session_id; END IF; IF TG_OP IN ('INSERT', 'UPDATE') THEN SELECT s.course_id INTO v_new_course_id FROM public.sessions s WHERE s.id = NEW.session_id; END IF; PERFORM public.recalc_course_rating_stats(v_old_course_id); IF v_new_course_id IS DISTINCT FROM v_old_course_id THEN PERFORM public.recalc_course_rating_stats(v_new_course_id); END IF; RETURN NULL; END; $function$
;

-- Function: update_course_rating_stats_on_session_course_change
CREATE OR REPLACE FUNCTION public.update_course_rating_stats_on_session_course_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN IF OLD.course_id IS DISTINCT FROM NEW.course_id THEN PERFORM public.recalc_course_rating_stats(OLD.course_id); PERFORM public.recalc_course_rating_stats(NEW.course_id); END IF; RETURN NULL; END; $function$
;

-- Function: update_course_rating_stats_on_session_delete
CREATE OR REPLACE FUNCTION public.update_course_rating_stats_on_session_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN PERFORM public.recalc_course_rating_stats(OLD.course_id); RETURN NULL; END; $function$
;

-- Function: update_course_session_count
CREATE OR REPLACE FUNCTION public.update_course_session_count()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO course_stats (course_id, session_count, member_count, updated_at)
    VALUES (NEW.course_id, 1, 0, now())
    ON CONFLICT (course_id) DO UPDATE SET
      session_count = course_stats.session_count + 1,
      updated_at = now();
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE course_stats SET
      session_count = GREATEST(session_count - 1, 0),
      updated_at = now()
    WHERE course_id = OLD.course_id;
    RETURN OLD;
  END IF;
END;
$function$
;

-- Function: update_help_video_stats
CREATE OR REPLACE FUNCTION public.update_help_video_stats()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ BEGIN DELETE FROM help_video_stats WHERE category NOT IN (SELECT DISTINCT category FROM help_videos); INSERT INTO help_video_stats (category, video_count, updated_at) SELECT category, count(*), now() FROM help_videos GROUP BY category ON CONFLICT (category) DO UPDATE SET video_count = EXCLUDED.video_count, updated_at = now(); RETURN NULL; END; $function$
;

-- Function: update_statistics_on_rating_change
CREATE OR REPLACE FUNCTION public.update_statistics_on_rating_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO statistics_counts (total_comments, total_suggestions, updated_at)
    VALUES (
      CASE WHEN NEW.comment IS NOT NULL AND NEW.comment <> '' THEN 1 ELSE 0 END,
      CASE WHEN NEW.suggestion IS NOT NULL AND NEW.suggestion <> '' THEN 1 ELSE 0 END,
      now()
    )
    ON CONFLICT (id) DO UPDATE SET
      total_comments = statistics_counts.total_comments + CASE WHEN NEW.comment IS NOT NULL AND NEW.comment <> '' THEN 1 ELSE 0 END,
      total_suggestions = statistics_counts.total_suggestions + CASE WHEN NEW.suggestion IS NOT NULL AND NEW.suggestion <> '' THEN 1 ELSE 0 END,
      updated_at = now();
    RETURN NEW;
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO statistics_counts (total_comments, total_suggestions, updated_at)
    VALUES (
      CASE WHEN NEW.comment IS NOT NULL AND NEW.comment <> '' THEN 1 ELSE 0 END,
      CASE WHEN NEW.suggestion IS NOT NULL AND NEW.suggestion <> '' THEN 1 ELSE 0 END,
      now()
    )
    ON CONFLICT (id) DO UPDATE SET
      total_comments = statistics_counts.total_comments
        + CASE WHEN NEW.comment IS NOT NULL AND NEW.comment <> '' THEN 1 ELSE 0 END
        - CASE WHEN OLD.comment IS NOT NULL AND OLD.comment <> '' THEN 1 ELSE 0 END,
      total_suggestions = statistics_counts.total_suggestions
        + CASE WHEN NEW.suggestion IS NOT NULL AND NEW.suggestion <> '' THEN 1 ELSE 0 END
        - CASE WHEN OLD.suggestion IS NOT NULL AND OLD.suggestion <> '' THEN 1 ELSE 0 END,
      updated_at = now();
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO statistics_counts (total_comments, total_suggestions, updated_at)
    VALUES (
      CASE WHEN OLD.comment IS NOT NULL AND OLD.comment <> '' THEN 1 ELSE 0 END,
      CASE WHEN OLD.suggestion IS NOT NULL AND OLD.suggestion <> '' THEN 1 ELSE 0 END,
      now()
    )
    ON CONFLICT (id) DO UPDATE SET
      total_comments = statistics_counts.total_comments - CASE WHEN OLD.comment IS NOT NULL AND OLD.comment <> '' THEN 1 ELSE 0 END,
      total_suggestions = statistics_counts.total_suggestions - CASE WHEN OLD.suggestion IS NOT NULL AND OLD.suggestion <> '' THEN 1 ELSE 0 END,
      updated_at = now();
    RETURN OLD;
  END IF;
END;
$function$
;
